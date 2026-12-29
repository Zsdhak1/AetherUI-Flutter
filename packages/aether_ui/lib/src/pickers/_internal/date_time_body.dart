import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../core/motion_effects.dart';
import 'date_time_calendar.dart';
import 'date_time_time.dart';
import 'date_time_trigger.dart';

class DateTimePickerBody extends StatefulWidget {
  const DateTimePickerBody(
    this.options, {
    super.key,
    this.controller,
    this.formattedText,
    this.showClearInFooter = false,
    this.compactTabs = false,
    this.dateTabLabel = 'Date',
    this.timeTabLabel = 'Time',
    this.onClose,
  });
  final AetherDateTimePicker options;
  final AetherOverlayController? controller;
  final String? formattedText;
  final bool showClearInFooter, compactTabs;
  final String dateTabLabel, timeTabLabel;
  final VoidCallback? onClose;
  @override
  State<DateTimePickerBody> createState() => _DateTimePickerBodyState();
}

class _DateTimePickerBodyState extends State<DateTimePickerBody> {
  AetherDateTimePicker get w => widget.options;
  late DateTime d = dateTimePickerSeed(w);
  bool months = false;
  int _compactTab = 0;
  late final _monthSlide = AetherSpringController(
    spec: dateTimeSpringSpec(520, 0.72),
  );
  late final _monthOpacity = AetherSpringController(
    value: 1,
    spec: dateTimeSpringSpec(620, 0.90),
  );
  late final _yearSlide = AetherSpringController(
    spec: dateTimeSpringSpec(520, 0.72),
  );
  late final _yearOpacity = AetherSpringController(
    value: 1,
    spec: dateTimeSpringSpec(620, 0.90),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    for (final s in [_monthSlide, _monthOpacity, _yearSlide, _yearOpacity]) {
      s.reduceMotion = reduce;
    }
  }

  @override
  void didUpdateWidget(DateTimePickerBody old) {
    super.didUpdateWidget(old);
    if (old.options.normalized != w.normalized && w.normalized != null) {
      d = w.normalized!;
    }
  }

  @override
  void dispose() {
    _monthSlide.dispose();
    _monthOpacity.dispose();
    _yearSlide.dispose();
    _yearOpacity.dispose();
    super.dispose();
  }

  void change(DateTime next) {
    setState(() => d = next);
    w.onChanged(next);
  }

  void move(int delta) {
    final next = DateTime.utc(d.year, d.month + delta * (months ? 12 : 1));
    if (next.year < w.minYear || next.year > w.maxYear) return;
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    if (!reduce) {
      if (months) {
        _yearSlide
          ..snapTo(delta * 22.0)
          ..animateTo(0.0);
        _yearOpacity
          ..snapTo(0.35)
          ..animateTo(1.0);
      } else {
        _monthSlide
          ..snapTo(delta * 22.0)
          ..animateTo(0.0);
        _monthOpacity
          ..snapTo(0.35)
          ..animateTo(1.0);
      }
    }
    change(dateTimePickerChange(w, d, year: next.year, month: next.month));
  }

  Widget calendar(BuildContext context) {
    final names = MaterialLocalizations.of(context);
    final colors = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    final start =
        (DateTime.utc(d.year, d.month).weekday - w.firstDayOfWeek) % 7;
    final count = DateTime.utc(d.year, d.month + 1, 0).day;
    final slide = months ? _yearSlide : _monthSlide;
    final op = months ? _yearOpacity : _monthOpacity;
    return SizedBox(
      width: 240,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              AetherIconButton(
                icon: AetherIcons.chevronLeft,
                semanticLabel: 'Previous',
                onPressed: d.year == w.minYear && (months || d.month == 1)
                    ? null
                    : () => move(-1),
              ),
              Expanded(
                child: Center(
                  child: _YmTogglePill(
                    label: months ? '${d.year}' : names.formatMonthYear(d),
                    expanded: months,
                    radius: shapes.sm,
                    colors: colors,
                    reduceMotion: reduce,
                    onTap: () => setState(() => months = !months),
                  ),
                ),
              ),
              AetherIconButton(
                icon: AetherIcons.chevronRight,
                semanticLabel: 'Next',
                onPressed: d.year == w.maxYear && (months || d.month == 12)
                    ? null
                    : () => move(1),
              ),
            ],
          ),
          if (!months)
            SizedBox(
              height: 24,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < 7; i++)
                    SizedBox(
                      width: 34,
                      child: Center(
                        child: Text(
                          names.narrowWeekdays[(w.firstDayOfWeek + i) % 7],
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ClipRect(
            child: ListenableBuilder(
              listenable: Listenable.merge([slide, op]),
              builder: (context, child) => Transform.translate(
                key: const ValueKey('calendarKick'),
                offset: Offset(slide.value, 0),
                child: Opacity(opacity: op.value.clamp(0.0, 1.0), child: child),
              ),
              child: DateTimeCalendarGrid(
                key: ValueKey(months),
                months: months,
                start: months ? 0 : start,
                count: months ? 12 : count,
                selected: months ? d.month : d.day,
                onPick: (n) {
                  if (months) {
                    months = false;
                    change(dateTimePickerChange(w, d, month: n));
                  } else {
                    change(dateTimePickerChange(w, d, day: n));
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _footerText() {
    final clock = w.mode != AetherDateTimeMode.date;
    final date = w.mode != AetherDateTimeMode.time;
    final h = w.use24Hour
        ? d.hour
        : d.hour % 12 == 0
        ? 12
        : d.hour % 12;
    final seconds = w.showSeconds ? ':${dateTimeTwoDigits(d.second)}' : '';
    final period = w.use24Hour ? '' : (d.hour < 12 ? ' AM' : ' PM');
    return [
      if (date)
        '${d.year}-${dateTimeTwoDigits(d.month)}-${dateTimeTwoDigits(d.day)}',
      if (clock)
        '${dateTimeTwoDigits(h)}:${dateTimeTwoDigits(d.minute)}$seconds$period',
    ].join('  ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AetherTheme.colorsOf(context);
    final period = d.hour ~/ 12;
    final showFooter = widget.onClose != null;
    final useTabs = w.mode == AetherDateTimeMode.dateTime && widget.compactTabs;
    final timeColumns = SizedBox(
      width: 212,
      height: 224,
      child: Row(
        children: [
          DateTimeTimeColumn(
            'Hour',
            w.use24Hour ? 24 : 12,
            w.use24Hour ? d.hour : d.hour % 12,
            (i) => change(
              dateTimePickerChange(
                w,
                d,
                hour: w.use24Hour ? i : i + 12 * period,
              ),
            ),
            (i) => dateTimeTwoDigits(!w.use24Hour && i == 0 ? 12 : i),
          ),
          DateTimeTimeColumn(
            'Minute',
            (60 / w.minuteStep).ceil(),
            d.minute ~/ w.minuteStep,
            (i) => change(dateTimePickerChange(w, d, minute: i * w.minuteStep)),
            (i) => dateTimeTwoDigits(i * w.minuteStep),
          ),
          if (w.showSeconds)
            DateTimeTimeColumn(
              'Second',
              60,
              d.second,
              (i) => change(dateTimePickerChange(w, d, second: i)),
              dateTimeTwoDigits,
            ),
          if (!w.use24Hour)
            DateTimeAmPmTrack(
              selectedIndex: period,
              onPick: (i) => change(
                dateTimePickerChange(w, d, hour: d.hour % 12 + i * 12),
              ),
            ),
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (useTabs)
          AetherSegmentedControl<int>(
            size: AetherControlSize.small,
            segments: [
              AetherSegment(
                value: 0,
                label: widget.dateTabLabel,
                icon: AetherIcons.calendarToday,
              ),
              AetherSegment(
                value: 1,
                label: widget.timeTabLabel,
                icon: AetherIcons.timer,
              ),
            ],
            value: _compactTab,
            onChanged: (v) => setState(() => _compactTab = v),
          ),
        if (useTabs)
          Center(child: _compactTab == 0 ? calendar(context) : timeColumns)
        else
          Wrap(
            spacing: 14,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              if (w.mode != AetherDateTimeMode.time) calendar(context),
              if (w.mode != AetherDateTimeMode.date) timeColumns,
            ],
          ),
        if (showFooter) ...[
          const AetherDivider(),
          Row(
            spacing: 8,
            children: [
              AetherButton(
                label: w.mode == AetherDateTimeMode.date ? 'Today' : 'Now',
                variant: AetherButtonVariant.text,
                size: AetherControlSize.small,
                onPressed: () {
                  final now = DateTime.now();
                  if (w.mode == AetherDateTimeMode.date) {
                    months = false;
                    change(
                      dateTimePickerChange(
                        w,
                        d,
                        year: now.year,
                        month: now.month,
                        day: now.day,
                      ),
                    );
                    widget.onClose?.call();
                  } else {
                    change(
                      dateTimePickerChange(
                        w,
                        d,
                        year: now.year,
                        month: now.month,
                        day: now.day,
                        hour: now.hour,
                        minute: now.minute,
                        second: now.second,
                      ),
                    );
                  }
                },
              ),
              if (w.mode == AetherDateTimeMode.dateTime)
                Expanded(
                  child: Text(
                    _footerText(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                )
              else
                const Spacer(),
              if (widget.showClearInFooter && w.onClear != null)
                AetherButton(
                  label: w.clearLabel,
                  variant: AetherButtonVariant.text,
                  tone: AetherTone.neutral,
                  size: AetherControlSize.small,
                  onPressed: () {
                    widget.onClose?.call();
                    w.onClear?.call();
                  },
                ),
              if (w.mode != AetherDateTimeMode.date)
                AetherButton(
                  label: 'Done',
                  size: AetherControlSize.small,
                  onPressed: widget.onClose,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _YmTogglePill extends StatefulWidget {
  const _YmTogglePill({
    required this.label,
    required this.expanded,
    required this.radius,
    required this.colors,
    required this.reduceMotion,
    required this.onTap,
  });
  final String label;
  final bool expanded, reduceMotion;
  final double radius;
  final AetherColorPalette colors;
  final VoidCallback onTap;
  @override
  State<_YmTogglePill> createState() => _YmTogglePillState();
}

class _YmTogglePillState extends State<_YmTogglePill> {
  bool _hovered = false, _pressed = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final fg = widget.expanded ? c.onPrimaryContainer : c.onSurface;
    final r = BorderRadius.circular(widget.radius);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AetherAnimatedColor(
          color: widget.expanded ? c.primaryContainer : Colors.transparent,
          duration: const Duration(milliseconds: 120),
          reduceMotion: widget.reduceMotion,
          builder: (_, bg, child) => Container(
            height: 28,
            decoration: BoxDecoration(color: bg, borderRadius: r),
            child: AetherStateLayer(
              hovered: _hovered,
              pressed: _pressed,
              color: fg,
              borderRadius: r,
              child: child,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: fg,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: widget.expanded ? 0.5 : 0.0,
                  duration: widget.reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  child: AetherIcon(
                    AetherIcons.expandMore,
                    size: 14,
                    color: widget.expanded
                        ? c.onPrimaryContainer
                        : c.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
