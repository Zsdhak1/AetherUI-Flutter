import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/src/interaction/magnetic.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {bool reduced = false}) => MaterialApp(
  home: AetherTheme(
    data: AetherThemeData(reduceMotion: reduced),
    child: AetherOverlayHost(
      child: Scaffold(
        body: SingleChildScrollView(
          child: Center(
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'AetherFormField emits zero notifyListeners during build across all status transitions',
    (t) async {
      final fieldKey = GlobalKey<AetherFormFieldState<String>>();
      String? helper;
      String? warning;
      String? success;
      String? errorText;
      late StateSetter rebuild;

      await t.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (_, setState) {
              rebuild = setState;
              return AetherFormField<String>(
                key: fieldKey,
                label: 'Status Field',
                helper: helper,
                warning: warning,
                success: success,
                errorText: errorText,
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Validator error' : null,
                builder: (state) => AetherTextField(onChanged: state.didChange),
              );
            },
          ),
        ),
      );

      var buildPhaseNotifications = 0;
      void recordIfBuilding() {
        if (SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
          buildPhaseNotifications++;
        }
      }

      final motionTransform = t.widget<MotionTransform>(
        find
            .descendant(
              of: find.byType(AetherFormField<String>),
              matching: find.byType(MotionTransform),
            )
            .first,
      );
      motionTransform.motion.addListener(recordIfBuilding);
      addTearDown(
        () => motionTransform.motion.removeListener(recordIfBuilding),
      );

      Listenable? attachedSpring;
      void attachSpringIfPresent() {
        final springFinders = find.descendant(
          of: find.byType(AetherFormField<String>),
          matching: find.byType(ListenableBuilder),
        );
        if (springFinders.evaluate().isNotEmpty) {
          final listenable = t
              .widget<ListenableBuilder>(springFinders.first)
              .listenable;
          if (!identical(listenable, attachedSpring)) {
            attachedSpring?.removeListener(recordIfBuilding);
            attachedSpring = listenable;
            listenable.addListener(recordIfBuilding);
          }
        }
      }

      addTearDown(() => attachedSpring?.removeListener(recordIfBuilding));

      // neutral -> helper
      rebuild(() => helper = 'Helpful hint');
      await t.pump();
      attachSpringIfPresent();
      await t.pumpAndSettle();
      expect(find.text('Helpful hint'), findsOneWidget);

      // helper -> warning
      rebuild(() => warning = 'Careful now');
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('Careful now'), findsOneWidget);

      // warning -> success
      rebuild(() {
        warning = null;
        success = 'Looks good';
      });
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('Looks good'), findsOneWidget);

      // success -> error via prop
      rebuild(() => errorText = 'External error');
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('External error'), findsOneWidget);

      // error -> neutral via prop clear
      rebuild(() {
        errorText = null;
        success = null;
        helper = null;
      });
      await t.pump();
      await t.pumpAndSettle();

      // neutral -> error via validate(), then re-validate while in error, then reset()
      expect(fieldKey.currentState!.validate(), isFalse);
      await t.pumpAndSettle();
      expect(find.text('Validator error'), findsOneWidget);

      expect(fieldKey.currentState!.validate(), isFalse);
      await t.pumpAndSettle();

      fieldKey.currentState!.reset();
      await t.pumpAndSettle();
      expect(find.text('Validator error'), findsNothing);

      expect(buildPhaseNotifications, 0);
    },
  );

  testWidgets('AetherFormField respects reduceMotion on error shake', (
    t,
  ) async {
    final key = GlobalKey<AetherFormFieldState<String>>();
    await t.pumpWidget(
      _app(
        AetherFormField<String>(
          key: key,
          label: 'Reduced',
          validator: (_) => 'Invalid',
          builder: (_) => const AetherTextField(),
        ),
        reduced: true,
      ),
    );
    final motion = t
        .widget<MotionTransform>(
          find
              .descendant(
                of: find.byType(AetherFormField<String>),
                matching: find.byType(MotionTransform),
              )
              .first,
        )
        .motion;
    var notifications = 0;
    motion.addListener(() => notifications++);
    expect(key.currentState!.validate(), isFalse);
    await t.pumpAndSettle();
    expect(notifications, 0);
    expect(find.text('Invalid'), findsOneWidget);
  });

  testWidgets(
    'AetherFormFieldScope propagates hasError, errorText, and enabled to descendants',
    (t) async {
      AetherFormFieldScope? captured;
      final key = GlobalKey<AetherFormFieldState<String>>();
      await t.pumpWidget(
        _app(
          AetherFormField<String>(
            key: key,
            label: 'Scoped',
            enabled: false,
            validator: (_) => 'Scoped failure',
            builder: (_) => Builder(
              builder: (ctx) {
                captured = AetherFormFieldScope.maybeOf(ctx);
                return const SizedBox(height: 20);
              },
            ),
          ),
        ),
      );
      expect(captured, isNotNull);
      expect(captured!.hasError, isFalse);
      expect(captured!.errorText, isNull);
      expect(captured!.enabled, isFalse);

      expect(key.currentState!.validate(), isFalse);
      await t.pumpAndSettle();
      expect(captured!.hasError, isTrue);
      expect(captured!.errorText, 'Scoped failure');
      expect(captured!.enabled, isFalse);
    },
  );

  testWidgets(
    'AetherSwitch, AetherSlider, and AetherRangeSlider display error visuals via invalid prop and AetherFormFieldScope',
    (t) async {
      final colors = AetherThemeData().colors;
      final formKey = GlobalKey<FormState>();

      await t.pumpWidget(
        _app(
          Form(
            key: formKey,
            child: Column(
              spacing: 16,
              children: [
                // Direct invalid: true
                AetherSwitch(
                  value: false,
                  onChanged: (_) {},
                  invalid: true,
                  label: 'Direct Switch',
                  description: 'Switch error desc',
                ),
                AetherSlider(
                  value: 0.5,
                  defaultValue: 0.0,
                  showValueLabel: true,
                  onChanged: (_) {},
                  invalid: true,
                ),
                AetherRangeSlider(
                  values: const RangeValues(0.2, 0.8),
                  onChanged: (_) {},
                  invalid: true,
                ),
                // Inherited via AetherFormFieldScope
                AetherFormField<bool>(
                  label: 'Scoped Switch',
                  initialValue: false,
                  validator: (v) => v == true ? null : 'Must enable',
                  builder: (s) => AetherSwitch(
                    value: s.value ?? false,
                    onChanged: s.didChange,
                    label: 'Inner Switch',
                    description: 'Scoped switch desc',
                  ),
                ),
                AetherFormField<double>(
                  label: 'Scoped Slider',
                  initialValue: 0.2,
                  validator: (v) => (v ?? 0) >= 0.5 ? null : 'Too low',
                  builder: (s) => AetherSlider(
                    value: s.value ?? 0.2,
                    defaultValue: 0.0,
                    showValueLabel: true,
                    onChanged: s.didChange,
                  ),
                ),
                AetherFormField<RangeValues>(
                  label: 'Scoped Range',
                  initialValue: const RangeValues(0.1, 0.3),
                  validator: (v) =>
                      (v != null && v.end >= 0.5) ? null : 'Range too narrow',
                  builder: (s) => AetherRangeSlider(
                    values: s.value ?? const RangeValues(0.1, 0.3),
                    onChanged: s.didChange,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // Verify direct invalid: true visuals
      final directSwitchRing = t.widget<AetherFocusRing>(
        find
            .descendant(
              of: find.byType(AetherSwitch).first,
              matching: find.byType(AetherFocusRing),
            )
            .first,
      );
      expect(directSwitchRing.invalid, isTrue);
      final directSwitchDesc = t.widget<Text>(find.text('Switch error desc'));
      expect(directSwitchDesc.style?.color, colors.danger);

      final directRangeBoxes = t
          .widgetList<AetherSurfaceBox>(
            find.descendant(
              of: find.byType(AetherRangeSlider).first,
              matching: find.byType(AetherSurfaceBox),
            ),
          )
          .where((b) => b.borderColor == colors.danger)
          .toList();
      expect(directRangeBoxes, hasLength(2));
      final directRangeRings = t
          .widgetList<AetherFocusRing>(
            find.descendant(
              of: find.byType(AetherRangeSlider).first,
              matching: find.byType(AetherFocusRing),
            ),
          )
          .toList();
      expect(directRangeRings, hasLength(2));
      expect(directRangeRings.every((r) => r.invalid), isTrue);

      // Before validation, scoped controls are not invalid.
      final scopedSwitchRingBefore = t.widget<AetherFocusRing>(
        find
            .descendant(
              of: find.byType(AetherSwitch).last,
              matching: find.byType(AetherFocusRing),
            )
            .first,
      );
      expect(scopedSwitchRingBefore.invalid, isFalse);

      // Validate form -> scoped controls become invalid.
      expect(formKey.currentState!.validate(), isFalse);
      await t.pumpAndSettle();

      final scopedSwitchRingAfter = t.widget<AetherFocusRing>(
        find
            .descendant(
              of: find.byType(AetherSwitch).last,
              matching: find.byType(AetherFocusRing),
            )
            .first,
      );
      expect(scopedSwitchRingAfter.invalid, isTrue);
      expect(
        t.widget<Text>(find.text('Scoped switch desc')).style?.color,
        colors.danger,
      );

      final scopedRangeBoxes = t
          .widgetList<AetherSurfaceBox>(
            find.descendant(
              of: find.byType(AetherRangeSlider).last,
              matching: find.byType(AetherSurfaceBox),
            ),
          )
          .where((b) => b.borderColor == colors.danger)
          .toList();
      expect(scopedRangeBoxes, hasLength(2));

      // Verify both direct and scoped sliders use danger accent color.
      final sliderStateLayers = t
          .widgetList<AetherStateLayer>(
            find.descendant(
              of: find.byType(AetherSlider),
              matching: find.byType(AetherStateLayer),
            ),
          )
          .toList();
      expect(sliderStateLayers, hasLength(2));
      for (final layer in sliderStateLayers) {
        expect(layer.color, colors.danger);
      }
    },
  );

  testWidgets(
    'AetherTextFormField and AetherTextAreaFormField sync external and internal controllers on edit, update, and reset',
    (t) async {
      final formKey = GlobalKey<FormState>();
      final extTextCtrl = TextEditingController(text: 'init-text');
      final altTextCtrl = TextEditingController(text: 'swapped-text');
      final extAreaCtrl = AetherTextFieldController(text: 'init-area');
      addTearDown(extTextCtrl.dispose);
      addTearDown(altTextCtrl.dispose);
      addTearDown(extAreaCtrl.dispose);

      var useAlt = false;
      late StateSetter rebuild;
      String? savedExtText;
      String? savedIntText;
      String? savedExtArea;
      String? savedIntArea;

      await t.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (_, setState) {
              rebuild = setState;
              return Form(
                key: formKey,
                child: Column(
                  spacing: 12,
                  children: [
                    AetherTextFormField(
                      key: const ValueKey('ext-text'),
                      controller: useAlt ? altTextCtrl : extTextCtrl,
                      label: 'External Text',
                      validator: (v) =>
                          (v == null || v.length < 3) ? 'Too short' : null,
                      onSaved: (v) => savedExtText = v,
                    ),
                    AetherTextFormField(
                      key: const ValueKey('int-text'),
                      initialValue: 'internal-text',
                      label: 'Internal Text',
                      validator: (v) => (v == null || v.isEmpty) ? 'Req' : null,
                      onSaved: (v) => savedIntText = v,
                    ),
                    AetherTextAreaFormField(
                      key: const ValueKey('ext-area'),
                      controller: extAreaCtrl,
                      label: 'External Area',
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Area req' : null,
                      onSaved: (v) => savedExtArea = v,
                    ),
                    AetherTextAreaFormField(
                      key: const ValueKey('int-area'),
                      initialValue: 'internal-area',
                      label: 'Internal Area',
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Int area req' : null,
                      onSaved: (v) => savedIntArea = v,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );

      // Edit all 4 fields via user input.
      await t.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('ext-text')),
          matching: find.byType(EditableText),
        ),
        'edited-text',
      );
      await t.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('int-text')),
          matching: find.byType(EditableText),
        ),
        'edited-internal',
      );
      await t.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('ext-area')),
          matching: find.byType(EditableText),
        ),
        'edited-area',
      );
      await t.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('int-area')),
          matching: find.byType(EditableText),
        ),
        'edited-internal-area',
      );
      await t.pumpAndSettle();

      expect(extTextCtrl.text, 'edited-text');
      expect(extAreaCtrl.text, 'edited-area');

      // Validate and save.
      expect(formKey.currentState!.validate(), isTrue);
      formKey.currentState!.save();
      expect(savedExtText, 'edited-text');
      expect(savedIntText, 'edited-internal');
      expect(savedExtArea, 'edited-area');
      expect(savedIntArea, 'edited-internal-area');

      // Reset -> all 4 fields and external controllers restore initial values.
      formKey.currentState!.reset();
      await t.pumpAndSettle();
      expect(extTextCtrl.text, 'init-text');
      expect(extAreaCtrl.text, 'init-area');
      expect(
        t
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(const ValueKey('int-text')),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        'internal-text',
      );
      expect(
        t
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(const ValueKey('int-area')),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        'internal-area',
      );

      // Programmatic controller mutation syncs to FormFieldState.
      extTextCtrl.text = 'x';
      await t.pump();
      expect(formKey.currentState!.validate(), isFalse);
      await t.pumpAndSettle();
      expect(find.text('Too short'), findsOneWidget);

      // Swap external controller via didUpdateWidget.
      rebuild(() => useAlt = true);
      await t.pumpAndSettle();
      expect(formKey.currentState!.validate(), isTrue);
      formKey.currentState!.save();
      expect(savedExtText, 'swapped-text');
    },
  );

  testWidgets(
    'all 13 *FormField wrappers support FormState.validate, save, and reset end-to-end',
    (t) async {
      final formKey = GlobalKey<FormState>();
      final initialDate = DateTime(2026, 5, 10, 9, 30);
      final updatedDate = DateTime(2026, 6, 15, 14, 0);
      const initialColor = Color(0xFF112233);
      const updatedColor = Color(0xFF445566);

      String? savedText;
      String? savedArea;
      String? savedCombo;
      int? savedSpin;
      double? savedDoubleSpin;
      DateTime? savedDate;
      Color? savedColor;
      bool? savedCheck;
      String? savedRadio;
      bool? savedSwitch;
      double? savedSlider;
      RangeValues? savedRange;
      List<String>? savedShortcut;

      final comboKey = GlobalKey<FormFieldState<String>>();
      final spinKey = GlobalKey<FormFieldState<int>>();
      final doubleSpinKey = GlobalKey<FormFieldState<double>>();
      final dateKey = GlobalKey<FormFieldState<DateTime>>();
      final colorKey = GlobalKey<FormFieldState<Color>>();
      final checkKey = GlobalKey<FormFieldState<bool>>();
      final radioKey = GlobalKey<FormFieldState<String>>();
      final switchKey = GlobalKey<FormFieldState<bool>>();
      final sliderKey = GlobalKey<FormFieldState<double>>();
      final rangeKey = GlobalKey<FormFieldState<RangeValues>>();
      final shortcutKey = GlobalKey<FormFieldState<List<String>>>();

      await t.pumpWidget(
        _app(
          Form(
            key: formKey,
            child: Column(
              spacing: 12,
              children: [
                AetherTextFormField(
                  key: const ValueKey('f-text'),
                  initialValue: '',
                  label: 'Text',
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Text required' : null,
                  onSaved: (v) => savedText = v,
                ),
                AetherTextAreaFormField(
                  key: const ValueKey('f-area'),
                  initialValue: '',
                  label: 'Area',
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Area required' : null,
                  onSaved: (v) => savedArea = v,
                ),
                AetherComboBoxFormField<String>(
                  key: comboKey,
                  label: 'Combo',
                  items: const ['Alpha', 'Beta'],
                  validator: (v) => v == null ? 'Combo required' : null,
                  onSaved: (v) => savedCombo = v,
                ),
                AetherSpinBoxFormField(
                  key: spinKey,
                  label: 'Spin',
                  initialValue: 0,
                  from: 0,
                  to: 10,
                  validator: (v) => (v ?? 0) < 2 ? 'Spin >= 2' : null,
                  onSaved: (v) => savedSpin = v,
                ),
                AetherDoubleSpinBoxFormField(
                  key: doubleSpinKey,
                  label: 'DoubleSpin',
                  initialValue: 0.0,
                  from: 0,
                  to: 10,
                  validator: (v) => (v ?? 0) < 1.5 ? 'Double >= 1.5' : null,
                  onSaved: (v) => savedDoubleSpin = v,
                ),
                AetherDateTimeFormField(
                  key: dateKey,
                  label: 'Date',
                  initialValue: initialDate,
                  validator: (v) =>
                      (v == null || v.isAtSameMomentAs(initialDate))
                      ? 'Pick new date'
                      : null,
                  onSaved: (v) => savedDate = v,
                ),
                AetherColorWellFormField(
                  key: colorKey,
                  label: 'Color',
                  initialValue: initialColor,
                  validator: (v) => v == initialColor ? 'Pick new color' : null,
                  onSaved: (v) => savedColor = v,
                ),
                AetherCheckBoxFormField(
                  key: checkKey,
                  label: 'Accept Terms',
                  initialValue: false,
                  validator: (v) => v == true ? null : 'Must accept',
                  onSaved: (v) => savedCheck = v,
                ),
                AetherRadioFormField<String>(
                  key: radioKey,
                  label: 'Plan',
                  items: const ['Free', 'Pro'],
                  validator: (v) => v == null ? 'Pick a plan' : null,
                  onSaved: (v) => savedRadio = v,
                ),
                AetherSwitchFormField(
                  key: switchKey,
                  label: 'Notifications',
                  initialValue: false,
                  validator: (v) => v == true ? null : 'Enable notifications',
                  onSaved: (v) => savedSwitch = v,
                ),
                AetherSliderFormField(
                  key: sliderKey,
                  label: 'Volume',
                  initialValue: 0.0,
                  min: 0,
                  max: 10,
                  validator: (v) => (v ?? 0) < 5 ? 'Volume >= 5' : null,
                  onSaved: (v) => savedSlider = v,
                ),
                AetherRangeSliderFormField(
                  key: rangeKey,
                  label: 'Range',
                  initialValue: const RangeValues(0, 10),
                  min: 0,
                  max: 10,
                  validator: (v) =>
                      (v != null && v.start >= 2) ? null : 'Start >= 2',
                  onSaved: (v) => savedRange = v,
                ),
                AetherKeySequenceFormField(
                  key: shortcutKey,
                  label: 'Shortcut',
                  initialValue: const [],
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Shortcut required' : null,
                  onSaved: (v) => savedShortcut = v,
                ),
              ],
            ),
          ),
        ),
      );

      // 1. Validate fails for all 13 fields and displays error messages.
      expect(formKey.currentState!.validate(), isFalse);
      await t.pumpAndSettle();
      for (final msg in const [
        'Text required',
        'Area required',
        'Combo required',
        'Spin >= 2',
        'Double >= 1.5',
        'Pick new date',
        'Pick new color',
        'Must accept',
        'Pick a plan',
        'Enable notifications',
        'Volume >= 5',
        'Start >= 2',
        'Shortcut required',
      ]) {
        expect(find.text(msg), findsOneWidget);
      }

      // 2. Populate valid values across all 13 fields.
      await t.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('f-text')),
          matching: find.byType(EditableText),
        ),
        'Hello',
      );
      await t.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('f-area')),
          matching: find.byType(EditableText),
        ),
        'Notes body',
      );
      comboKey.currentState!.didChange('Beta');
      spinKey.currentState!.didChange(4);
      doubleSpinKey.currentState!.didChange(2.5);
      dateKey.currentState!.didChange(updatedDate);
      colorKey.currentState!.didChange(updatedColor);
      await t.ensureVisible(find.text('Accept Terms'));
      await t.tap(find.text('Accept Terms'));
      await t.ensureVisible(find.text('Pro'));
      await t.tap(find.text('Pro'));
      await t.ensureVisible(find.text('Notifications'));
      await t.tap(find.text('Notifications'));
      sliderKey.currentState!.didChange(7.0);
      rangeKey.currentState!.didChange(const RangeValues(3, 8));
      shortcutKey.currentState!.didChange(const ['Ctrl+K']);
      await t.pumpAndSettle();

      // 3. Validate passes and save captures every value.
      expect(formKey.currentState!.validate(), isTrue);
      await t.pumpAndSettle();
      formKey.currentState!.save();

      expect(savedText, 'Hello');
      expect(savedArea, 'Notes body');
      expect(savedCombo, 'Beta');
      expect(savedSpin, 4);
      expect(savedDoubleSpin, 2.5);
      expect(savedDate, updatedDate);
      expect(savedColor, updatedColor);
      expect(savedCheck, isTrue);
      expect(savedRadio, 'Pro');
      expect(savedSwitch, isTrue);
      expect(savedSlider, 7.0);
      expect(savedRange, const RangeValues(3, 8));
      expect(savedShortcut, const ['Ctrl+K']);

      // 4. Reset restores every field to its initialValue.
      formKey.currentState!.reset();
      await t.pumpAndSettle();
      formKey.currentState!.save();

      expect(savedText, '');
      expect(savedArea, '');
      expect(savedCombo, isNull);
      expect(savedSpin, 0);
      expect(savedDoubleSpin, 0.0);
      expect(savedDate, initialDate);
      expect(savedColor, initialColor);
      expect(savedCheck, isFalse);
      expect(savedRadio, isNull);
      expect(savedSwitch, isFalse);
      expect(savedSlider, 0.0);
      expect(savedRange, const RangeValues(0, 10));
      expect(savedShortcut, isEmpty);
      expect(find.text('Click to record'), findsOneWidget);
    },
  );

  testWidgets('AetherKeySequenceInput records shortcut and syncs FormField', (
    t,
  ) async {
    final formKey = GlobalKey<FormState>();
    List<String>? saved;
    await t.pumpWidget(
      _app(
        Form(
          key: formKey,
          child: AetherKeySequenceFormField(
            label: 'Hotkey',
            validator: (v) => (v == null || v.isEmpty) ? 'Needed' : null,
            onSaved: (v) => saved = v,
          ),
        ),
      ),
    );
    await t.tap(find.byType(AetherKeySequenceInput));
    await t.pump();
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyK);
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyK);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pumpAndSettle();

    expect(formKey.currentState!.validate(), isTrue);
    formKey.currentState!.save();
    expect(saved, isNotEmpty);

    formKey.currentState!.reset();
    await t.pumpAndSettle();
    expect(formKey.currentState!.validate(), isFalse);
  });
}
