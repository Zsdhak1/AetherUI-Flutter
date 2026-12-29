import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';
import '_internal/date_time_body.dart';
import '_internal/date_time_trigger.dart';

enum AetherDateTimeMode { date, time, dateTime }

class AetherDateTimePicker extends StatefulWidget {
  const AetherDateTimePicker({
    super.key,
    this.value,
    required this.onChanged,
    this.onClear,
    this.clearable = false,
    this.clearLabel = 'Clear',
    this.placeholder,
    this.initialDate,
    this.size = AetherControlSize.standard,
    this.mode = AetherDateTimeMode.dateTime,
    this.use24Hour = true,
    this.showSeconds = false,
    this.minuteStep = 1,
    this.firstDayOfWeek = 1,
    this.minYear = 1970,
    this.maxYear = 2099,
    this.invalid = false,
    this.pill = false,
    this.enabled = true,
  }) : assert(minYear <= maxYear),
       assert(firstDayOfWeek >= 1 && firstDayOfWeek <= 7),
       assert(minuteStep > 0 && minuteStep <= 60);
  final DateTime? value, initialDate;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onClear;
  final bool clearable, invalid, pill, enabled;
  final String clearLabel;
  final String? placeholder;
  final AetherControlSize size;
  final AetherDateTimeMode mode;
  final bool use24Hour, showSeconds;

  /// Weekdays follow DateTime.monday through DateTime.sunday.
  final int firstDayOfWeek;
  final int minuteStep, minYear, maxYear;
  DateTime? get normalized =>
      value == null ? null : dateTimePickerChange(this, value!);

  @override
  State<AetherDateTimePicker> createState() => AetherDateTimePickerState();
}

/// Imperatively presents an Aether date/time picker dialog and resolves to
/// the confirmed [DateTime], or `null` if cancelled/dismissed.
Future<DateTime?> showAetherDatePicker({
  required BuildContext context,
  DateTime? initialValue,
  AetherDateTimeMode mode = AetherDateTimeMode.date,
  String? title,
  String confirmText = 'OK',
  String cancelText = 'Cancel',
  bool use24Hour = true,
  bool showSeconds = false,
  int minuteStep = 1,
  int firstDayOfWeek = 1,
  int minYear = 1970,
  int maxYear = 2099,
  bool adaptToBottomSheet = true,
  String dateTabLabel = 'Date',
  String timeTabLabel = 'Time',
  bool useRootNavigator = true,
}) {
  final seed = initialValue ?? DateTime.now();
  var draft = seed;
  final isCompact = MediaQuery.sizeOf(context).width < 600;
  final compactTabs = mode == AetherDateTimeMode.dateTime && isCompact;
  final width = mode == AetherDateTimeMode.dateTime && !compactTabs
      ? 548.0
      : compactTabs
      ? 340.0
      : 320.0;
  return showAetherDialog<DateTime>(
    context: context,
    width: width,
    adaptToBottomSheet: adaptToBottomSheet,
    header: title == null ? null : Text(title),
    useRootNavigator: useRootNavigator,
    builder: (ctx) {
      final options = AetherDateTimePicker(
        value: draft,
        mode: mode,
        use24Hour: use24Hour,
        showSeconds: showSeconds,
        minuteStep: minuteStep,
        firstDayOfWeek: firstDayOfWeek,
        minYear: minYear,
        maxYear: maxYear,
        onChanged: (v) => draft = v,
      );
      draft = dateTimePickerSeed(options);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Center(
            child: DateTimePickerBody(
              options,
              compactTabs: compactTabs,
              dateTabLabel: dateTabLabel,
              timeTabLabel: timeTabLabel,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              AetherButton(
                label: cancelText,
                variant: AetherButtonVariant.text,
                tone: AetherTone.neutral,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
              AetherButton(
                label: confirmText,
                onPressed: () => Navigator.of(ctx).pop(draft),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class AetherDateTimePickerState extends State<AetherDateTimePicker> {
  final handle = AetherOverlayController();
  final _focus = FocusNode();
  final _shake = AetherShakeController(style: AetherShakeStyle.standard);
  late final _focusExpand = AetherSpringController(
    spec: dateTimeSpringSpec(560, 0.52),
  );
  late final _chevron = AetherSpringController(
    spec: dateTimeSpringSpec(560, 0.56),
  );
  late final _clearSpring = AetherSpringController(
    spec: dateTimeSpringSpec(900, 0.56),
  );
  final _stateOpacity = AetherTimedScalar(0.0);
  final _clearStateOpacity = AetherTimedScalar(0.0);
  AetherTimedColor? _bgColor, _borderColor, _iconColor;
  bool _focused = false,
      _opened = false,
      _hovered = false,
      _pressed = false,
      _clearHovered = false,
      _clearPressed = false,
      _wasActive = false,
      _primed = false;

  /// Triggers the 250 ms 5-segment horizontal validation shake matching Qt's
  /// `DateTimePicker.shake()`.
  void shake() => _shake.trigger();

  void _syncActive() {
    final active = widget.enabled && (_focused || _opened);
    _focusExpand.updateSpec(
      active ? dateTimeSpringSpec(520, 0.42) : dateTimeSpringSpec(560, 0.52),
    );
    if (active && !_wasActive && !_focusExpand.reduceMotion) {
      _focusExpand.kick(math.max(0.0, 12.0 - _focusExpand.velocity));
    }
    _wasActive = active;
    _focusExpand.animateTo(active ? 1.0 : 0.0);
  }

  String _formatLabel(DateTime? d, bool date, bool clock) {
    if (d == null) {
      return widget.placeholder ??
          switch (widget.mode) {
            AetherDateTimeMode.date => 'Select date',
            AetherDateTimeMode.time => 'Select time',
            AetherDateTimeMode.dateTime => 'Select date & time',
          };
    }
    final h = widget.use24Hour
        ? d.hour
        : d.hour % 12 == 0
        ? 12
        : d.hour % 12;
    final seconds = widget.showSeconds ? ':${dateTimeTwoDigits(d.second)}' : '';
    final period = widget.use24Hour ? '' : (d.hour < 12 ? ' AM' : ' PM');
    return [
      if (date)
        '${d.year}-${dateTimeTwoDigits(d.month)}-${dateTimeTwoDigits(d.day)}',
      if (clock)
        '${dateTimeTwoDigits(h)}:${dateTimeTwoDigits(d.minute)}$seconds$period',
    ].join('  ');
  }

  void _syncTriggerVisuals(
    AetherColorPalette colors,
    bool dark,
    bool showClear,
  ) {
    _clearSpring.animateTo(showClear ? 1.0 : 0.0);
    if (!_primed) _clearSpring.snapTo(showClear ? 1.0 : 0.0);

    final active = widget.enabled && (_focused || _opened);
    final bgTarget = !widget.enabled
        ? colors.surfaceContainer
        : dark
        ? colors.surfaceContainerLow
        : colors.surfaceContainerLowest;
    final borderTarget = widget.invalid
        ? colors.danger
        : !widget.enabled
        ? colors.outlineVariant
        : active
        ? colors.primary
        : colors.outline;
    final iconTarget = !widget.enabled
        ? colors.outline
        : widget.invalid
        ? colors.danger
        : active
        ? colors.primary
        : colors.onSurfaceVariant;
    _bgColor ??= AetherTimedColor(bgTarget);
    _borderColor ??= AetherTimedColor(borderTarget);
    _iconColor ??= AetherTimedColor(iconTarget);
    const dur = Duration(milliseconds: 120);
    _bgColor!.animateTo(bgTarget, duration: dur, curve: Curves.easeOutCubic);
    _borderColor!.animateTo(
      borderTarget,
      duration: dur,
      curve: Curves.easeOutCubic,
    );
    _iconColor!.animateTo(
      iconTarget,
      duration: dur,
      curve: Curves.easeOutCubic,
    );

    final stateTarget = !widget.enabled
        ? 0.0
        : _pressed
        ? 0.12
        : (_hovered && !_opened)
        ? 0.08
        : 0.0;
    final clearStateTarget = _clearPressed
        ? 0.12
        : _clearHovered
        ? 0.08
        : 0.0;
    if (!_primed) {
      _primed = true;
      _stateOpacity.snapTo(stateTarget);
      _clearStateOpacity.snapTo(clearStateTarget);
    } else {
      _stateOpacity.animateTo(
        stateTarget,
        duration: Duration(milliseconds: _pressed ? 60 : 120),
        curve: Curves.easeOutCubic,
      );
      _clearStateOpacity.animateTo(
        clearStateTarget,
        duration: Duration(milliseconds: _clearPressed ? 60 : 120),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    _shake.reduceMotion = reduce;
    _focusExpand.reduceMotion = reduce;
    _chevron.reduceMotion = reduce;
    _clearSpring.reduceMotion = reduce;
    _stateOpacity.reduceMotion = reduce;
    _clearStateOpacity.reduceMotion = reduce;
    _bgColor?.reduceMotion = reduce;
    _borderColor?.reduceMotion = reduce;
    _iconColor?.reduceMotion = reduce;
  }

  @override
  void didUpdateWidget(AetherDateTimePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) _syncActive();
  }

  @override
  void dispose() {
    _focus.dispose();
    _shake.dispose();
    _focusExpand.dispose();
    _chevron.dispose();
    _clearSpring.dispose();
    _stateOpacity.dispose();
    _clearStateOpacity.dispose();
    _bgColor?.dispose();
    _borderColor?.dispose();
    _iconColor?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = AetherTheme.of(context);
    final colors = theme.colors;
    final shapes = theme.shapes;
    final metrics = theme.metrics;
    final dark = theme.brightness == Brightness.dark;
    final hairline = AetherTheme.layoutOf(context).hairline;
    final d = widget.normalized;
    final clock = widget.mode != AetherDateTimeMode.date;
    final date = widget.mode != AetherDateTimeMode.time;
    final label = _formatLabel(d, date, clock);
    final showClear =
        widget.enabled &&
        (widget.clearable || widget.onClear != null) &&
        d != null &&
        widget.onClear != null;
    _syncTriggerVisuals(colors, dark, showClear);

    final h = widget.size.height(metrics);
    final padH = widget.size == AetherControlSize.small ? 10.0 : 12.0;
    final iconSize = widget.size == AetherControlSize.small ? 14.0 : 16.0;
    final clearBtnSize = widget.size == AetherControlSize.small ? 18.0 : 20.0;
    final haloColor = (widget.invalid ? colors.danger : colors.primary)
        .withValues(alpha: dark ? 0.26 : 0.18);
    final stacked = date && clock && MediaQuery.sizeOf(context).width < 540;
    final popW = date && clock && !stacked ? 500.0 : 274.0;
    final popMaxH = stacked ? 612.0 : 380.0;

    return AetherOverlayAnchor(
      controller: handle,
      enabled: widget.enabled,
      layer: AetherOverlayLayer.popover,
      kind: AetherPopupKind.popover,
      closeTimeout: const Duration(milliseconds: 185),
      onChanged: (v) {
        setState(() => _opened = v);
        _chevron.animateTo(v ? 180.0 : 0.0);
        _syncActive();
      },
      builder: (_, anchor, viewport, c) => DateTimePopupPositioner(
        picker: widget,
        anchor: anchor,
        viewport: viewport,
        controller: c,
        popW: popW,
        popMaxH: popMaxH,
        startRadius: shapes.sm,
        formattedText: label,
        showClearInFooter: widget.mode == AetherDateTimeMode.date && showClear,
      ),
      childBuilder: (_, open) => DateTimeTriggerField(
        picker: widget,
        open: open,
        handle: handle,
        focusNode: _focus,
        shake: _shake,
        focusExpand: _focusExpand,
        chevron: _chevron,
        clearSpring: _clearSpring,
        stateOpacity: _stateOpacity,
        clearStateOpacity: _clearStateOpacity,
        bgColor: _bgColor!,
        borderColor: _borderColor!,
        iconColor: _iconColor!,
        label: label,
        hasValue: d != null,
        hasDate: date,
        opened: _opened,
        showClear: showClear,
        height: h,
        padH: padH,
        iconSize: iconSize,
        clearBtnSize: clearBtnSize,
        radiusSm: shapes.sm,
        hairline: hairline,
        haloColor: haloColor,
        onFocusChange: (v) {
          setState(() => _focused = v);
          _syncActive();
        },
        onHoveredChanged: (v) => setState(() => _hovered = v),
        onPressedChanged: (v) => setState(() => _pressed = v),
        onClearHoveredChanged: (v) => setState(() => _clearHovered = v),
        onClearPressedChanged: (v) => setState(() => _clearPressed = v),
      ),
    );
  }
}
