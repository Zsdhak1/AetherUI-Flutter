import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Localized strings for AetherUI widgets, tooltips, and accessibility labels.
///
/// Register [AetherLocalizations.delegate] in `MaterialApp.localizationsDelegates`
/// or `WidgetsApp.localizationsDelegates` to enable built-in English (`en`) and
/// Simplified Chinese (`zh`) translations.
///
/// To add another language or customize individual strings, subclass
/// [DefaultAetherLocalizations] and supply a custom [LocalizationsDelegate].
abstract class AetherLocalizations {
  /// Default delegate supporting English (`en`) and Simplified Chinese (`zh`).
  static const LocalizationsDelegate<AetherLocalizations> delegate =
      _AetherLocalizationsDelegate();

  /// Returns the nearest [AetherLocalizations] in [context], falling back to
  /// [DefaultAetherLocalizations] when no delegate is registered.
  static AetherLocalizations of(BuildContext context) =>
      Localizations.of<AetherLocalizations>(context, AetherLocalizations) ??
      const DefaultAetherLocalizations();

  /// Returns the nearest [AetherLocalizations] in [context], or `null` if none
  /// is registered.
  static AetherLocalizations? maybeOf(BuildContext context) =>
      Localizations.of<AetherLocalizations>(context, AetherLocalizations);

  // Common actions & chrome
  String get okLabel;
  String get confirmLabel;
  String get cancelLabel;
  String get doneLabel;
  String get closeLabel;
  String get clearLabel;
  String get resetLabel;
  String get backLabel;
  String get previousLabel;
  String get nextLabel;
  String get moreLabel;
  String get loadingLabel;
  String get copyLabel;
  String get copiedLabel;
  String get modalBarrierDismissLabel;

  // Controls
  String get clearSelectionLabel;
  String get showPasswordLabel;
  String get hidePasswordLabel;
  String get decreaseLabel;
  String get increaseLabel;
  String get moreOptionsLabel;
  String get openActionsLabel;
  String get closeActionsLabel;
  String get rangeLowerLabel;
  String get rangeUpperLabel;
  String rangeSliderLabel(String baseLabel, {required bool isUpper});
  String resetToValueLabel(String formattedValue);
  String removeItemLabel(String itemLabel);

  // Data table
  String get selectAllLabel;
  String get deselectAllLabel;

  // Overlays, combo box, menus & command palette
  String get selectPlaceholder;
  String get filterHintText;
  String get noMatchesLabel;
  String get searchCommandsHintText;
  String get noMatchingCommandsLabel;

  // Date & time picker
  String get dateTabLabel;
  String get timeTabLabel;
  String get selectDatePlaceholder;
  String get selectTimePlaceholder;
  String get selectDateTimePlaceholder;
  String get todayLabel;
  String get nowLabel;
  String get hourLabel;
  String get minuteLabel;
  String get secondLabel;
  String get periodLabel;
  String get anteMeridiemAbbreviation;
  String get postMeridiemAbbreviation;

  /// Narrow weekday labels starting from Sunday (index 0 = Sunday).
  List<String> get narrowWeekdays;

  /// Short month labels from January (index 0) through December (index 11).
  List<String> get shortMonths;

  /// Formats the month and year header for calendar views.
  String formatMonthYear(DateTime date);

  // Color picker
  String get colorPlaneLabel;
  String get colorHueLabel;
  String get colorAlphaLabel;
  String get colorHexLabel;
  String colorChannelSliderLabel(String channel);

  // Mobile widgets
  String get moreActionsLabel;
  String get showLeadingActionsLabel;
  String get showTrailingActionsLabel;
  String get zoomOutLabel;
  String get zoomInLabel;
  String get resetZoomLabel;
  String pageIndicatorLabel(int page, int count);

  // Navigation & workspace
  String get collapseRailLabel;
  String get expandRailLabel;
  String closeTabLabel(String label);
  String get closeDrawerLabel;
  String get closeInspectorLabel;
  String get hideInspectorLabel;
  String get showInspectorLabel;

  // Window, drop zone & key sequence
  String get windowMinimizeLabel;
  String get windowMaximizeLabel;
  String get windowRestoreLabel;
  String get windowCloseLabel;
  String get dropZoneReleaseLabel;
  String get dropZoneIdleLabel;
  String dropZoneUnsupportedFileError(String fileNames);
  String get recordShortcutLabel;
  String get pressKeysPrompt;
  String get clickToRecordPrompt;
  String get recordingStatusLabel;
  String get clearShortcutLabel;
}

/// Default English implementation of [AetherLocalizations].
///
/// Subclass this class to customize individual strings or add translations for
/// additional locales without overriding every getter.
class DefaultAetherLocalizations implements AetherLocalizations {
  const DefaultAetherLocalizations();

  static const List<String> _fullMonths = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  // Common actions & chrome
  @override
  String get okLabel => 'OK';
  @override
  String get confirmLabel => 'Confirm';
  @override
  String get cancelLabel => 'Cancel';
  @override
  String get doneLabel => 'Done';
  @override
  String get closeLabel => 'Close';
  @override
  String get clearLabel => 'Clear';
  @override
  String get resetLabel => 'Reset';
  @override
  String get backLabel => 'Back';
  @override
  String get previousLabel => 'Previous';
  @override
  String get nextLabel => 'Next';
  @override
  String get moreLabel => 'More';
  @override
  String get loadingLabel => 'Loading';
  @override
  String get copyLabel => 'Copy';
  @override
  String get copiedLabel => 'Copied';
  @override
  String get modalBarrierDismissLabel => 'Dismiss';

  // Controls
  @override
  String get clearSelectionLabel => 'Clear selection';
  @override
  String get showPasswordLabel => 'Show password';
  @override
  String get hidePasswordLabel => 'Hide password';
  @override
  String get decreaseLabel => 'Decrease';
  @override
  String get increaseLabel => 'Increase';
  @override
  String get moreOptionsLabel => 'More options';
  @override
  String get openActionsLabel => 'Open actions';
  @override
  String get closeActionsLabel => 'Close actions';
  @override
  String get rangeLowerLabel => 'Lower';
  @override
  String get rangeUpperLabel => 'Upper';
  @override
  String rangeSliderLabel(String baseLabel, {required bool isUpper}) =>
      '$baseLabel ${isUpper ? 'upper' : 'lower'}';
  @override
  String resetToValueLabel(String formattedValue) => 'Reset to $formattedValue';
  @override
  String removeItemLabel(String itemLabel) => 'Remove $itemLabel';

  // Data table
  @override
  String get selectAllLabel => 'Select all';
  @override
  String get deselectAllLabel => 'Deselect all';

  // Overlays, combo box, menus & command palette
  @override
  String get selectPlaceholder => 'Select';
  @override
  String get filterHintText => 'Filter…';
  @override
  String get noMatchesLabel => 'No matches';
  @override
  String get searchCommandsHintText => 'Search commands';
  @override
  String get noMatchingCommandsLabel => 'No matching commands';

  // Date & time picker
  @override
  String get dateTabLabel => 'Date';
  @override
  String get timeTabLabel => 'Time';
  @override
  String get selectDatePlaceholder => 'Select date';
  @override
  String get selectTimePlaceholder => 'Select time';
  @override
  String get selectDateTimePlaceholder => 'Select date & time';
  @override
  String get todayLabel => 'Today';
  @override
  String get nowLabel => 'Now';
  @override
  String get hourLabel => 'Hour';
  @override
  String get minuteLabel => 'Minute';
  @override
  String get secondLabel => 'Second';
  @override
  String get periodLabel => 'Period';
  @override
  String get anteMeridiemAbbreviation => 'AM';
  @override
  String get postMeridiemAbbreviation => 'PM';
  @override
  List<String> get narrowWeekdays => const <String>[
    'S',
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
  ];
  @override
  List<String> get shortMonths => const <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  @override
  String formatMonthYear(DateTime date) =>
      '${_fullMonths[date.month - 1]} ${date.year}';

  // Color picker
  @override
  String get colorPlaneLabel => 'Plane';
  @override
  String get colorHueLabel => 'Hue';
  @override
  String get colorAlphaLabel => 'Alpha';
  @override
  String get colorHexLabel => 'Hex';
  @override
  String colorChannelSliderLabel(String channel) => '$channel slider';

  // Mobile widgets
  @override
  String get moreActionsLabel => 'More actions';
  @override
  String get showLeadingActionsLabel => 'Show leading actions';
  @override
  String get showTrailingActionsLabel => 'Show trailing actions';
  @override
  String get zoomOutLabel => 'Zoom out';
  @override
  String get zoomInLabel => 'Zoom in';
  @override
  String get resetZoomLabel => 'Reset zoom';
  @override
  String pageIndicatorLabel(int page, int count) => 'Page $page of $count';

  // Navigation & workspace
  @override
  String get collapseRailLabel => 'Collapse rail';
  @override
  String get expandRailLabel => 'Expand rail';
  @override
  String closeTabLabel(String label) => 'Close $label';
  @override
  String get closeDrawerLabel => 'Close drawer';
  @override
  String get closeInspectorLabel => 'Close inspector';
  @override
  String get hideInspectorLabel => 'Hide inspector';
  @override
  String get showInspectorLabel => 'Show inspector';

  // Window, drop zone & key sequence
  @override
  String get windowMinimizeLabel => 'Minimize';
  @override
  String get windowMaximizeLabel => 'Maximize';
  @override
  String get windowRestoreLabel => 'Restore';
  @override
  String get windowCloseLabel => 'Close';
  @override
  String get dropZoneReleaseLabel => 'Release to add files';
  @override
  String get dropZoneIdleLabel => 'Drop files or click to browse';
  @override
  String dropZoneUnsupportedFileError(String fileNames) =>
      'Unsupported file type — $fileNames';
  @override
  String get recordShortcutLabel => 'Record shortcut';
  @override
  String get pressKeysPrompt => 'Press keys…';
  @override
  String get clickToRecordPrompt => 'Click to record';
  @override
  String get recordingStatusLabel => 'Recording...';
  @override
  String get clearShortcutLabel => 'Clear shortcut';
}

/// Built-in Simplified Chinese (`zh`) implementation of [AetherLocalizations].
class _ZhAetherLocalizations extends DefaultAetherLocalizations {
  const _ZhAetherLocalizations();

  // Common actions & chrome
  @override
  String get okLabel => '确定';
  @override
  String get confirmLabel => '确认';
  @override
  String get cancelLabel => '取消';
  @override
  String get doneLabel => '完成';
  @override
  String get closeLabel => '关闭';
  @override
  String get clearLabel => '清除';
  @override
  String get resetLabel => '重置';
  @override
  String get backLabel => '返回';
  @override
  String get previousLabel => '上一个';
  @override
  String get nextLabel => '下一个';
  @override
  String get moreLabel => '更多';
  @override
  String get loadingLabel => '加载中';
  @override
  String get copyLabel => '复制';
  @override
  String get copiedLabel => '已复制';
  @override
  String get modalBarrierDismissLabel => '关闭';

  // Controls
  @override
  String get clearSelectionLabel => '清除选择';
  @override
  String get showPasswordLabel => '显示密码';
  @override
  String get hidePasswordLabel => '隐藏密码';
  @override
  String get decreaseLabel => '减少';
  @override
  String get increaseLabel => '增加';
  @override
  String get moreOptionsLabel => '更多选项';
  @override
  String get openActionsLabel => '展开操作';
  @override
  String get closeActionsLabel => '关闭操作';
  @override
  String get rangeLowerLabel => '下限';
  @override
  String get rangeUpperLabel => '上限';
  @override
  String rangeSliderLabel(String baseLabel, {required bool isUpper}) =>
      '$baseLabel${isUpper ? '上限' : '下限'}';
  @override
  String resetToValueLabel(String formattedValue) => '重置为 $formattedValue';
  @override
  String removeItemLabel(String itemLabel) => '移除 $itemLabel';

  // Data table
  @override
  String get selectAllLabel => '全选';
  @override
  String get deselectAllLabel => '取消全选';

  // Overlays, combo box, menus & command palette
  @override
  String get selectPlaceholder => '请选择';
  @override
  String get filterHintText => '筛选…';
  @override
  String get noMatchesLabel => '无匹配项';
  @override
  String get searchCommandsHintText => '搜索命令';
  @override
  String get noMatchingCommandsLabel => '无匹配命令';

  // Date & time picker
  @override
  String get dateTabLabel => '日期';
  @override
  String get timeTabLabel => '时间';
  @override
  String get selectDatePlaceholder => '选择日期';
  @override
  String get selectTimePlaceholder => '选择时间';
  @override
  String get selectDateTimePlaceholder => '选择日期和时间';
  @override
  String get todayLabel => '今天';
  @override
  String get nowLabel => '此刻';
  @override
  String get hourLabel => '时';
  @override
  String get minuteLabel => '分';
  @override
  String get secondLabel => '秒';
  @override
  String get periodLabel => '时段';
  @override
  String get anteMeridiemAbbreviation => '上午';
  @override
  String get postMeridiemAbbreviation => '下午';
  @override
  List<String> get narrowWeekdays => const <String>[
    '日',
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
  ];
  @override
  List<String> get shortMonths => const <String>[
    '1月',
    '2月',
    '3月',
    '4月',
    '5月',
    '6月',
    '7月',
    '8月',
    '9月',
    '10月',
    '11月',
    '12月',
  ];
  @override
  String formatMonthYear(DateTime date) => '${date.year}年${date.month}月';

  // Color picker
  @override
  String get colorPlaneLabel => '色板';
  @override
  String get colorHueLabel => '色相';
  @override
  String get colorAlphaLabel => '透明度';
  @override
  String get colorHexLabel => '十六进制';
  @override
  String colorChannelSliderLabel(String channel) => '$channel 滑块';

  // Mobile widgets
  @override
  String get moreActionsLabel => '更多操作';
  @override
  String get showLeadingActionsLabel => '显示左侧操作';
  @override
  String get showTrailingActionsLabel => '显示右侧操作';
  @override
  String get zoomOutLabel => '缩小';
  @override
  String get zoomInLabel => '放大';
  @override
  String get resetZoomLabel => '重置缩放';
  @override
  String pageIndicatorLabel(int page, int count) => '第 $page 页，共 $count 页';

  // Navigation & workspace
  @override
  String get collapseRailLabel => '收起导航栏';
  @override
  String get expandRailLabel => '展开导航栏';
  @override
  String closeTabLabel(String label) => '关闭 $label';
  @override
  String get closeDrawerLabel => '关闭抽屉';
  @override
  String get closeInspectorLabel => '关闭检查器';
  @override
  String get hideInspectorLabel => '隐藏检查器';
  @override
  String get showInspectorLabel => '显示检查器';

  // Window, drop zone & key sequence
  @override
  String get windowMinimizeLabel => '最小化';
  @override
  String get windowMaximizeLabel => '最大化';
  @override
  String get windowRestoreLabel => '还原';
  @override
  String get windowCloseLabel => '关闭';
  @override
  String get dropZoneReleaseLabel => '松开以添加文件';
  @override
  String get dropZoneIdleLabel => '拖放文件或点击浏览';
  @override
  String dropZoneUnsupportedFileError(String fileNames) =>
      '不支持的文件类型 — $fileNames';
  @override
  String get recordShortcutLabel => '录制快捷键';
  @override
  String get pressKeysPrompt => '请按键…';
  @override
  String get clickToRecordPrompt => '点击录制';
  @override
  String get recordingStatusLabel => '录制中...';
  @override
  String get clearShortcutLabel => '清除快捷键';
}

class _AetherLocalizationsDelegate
    extends LocalizationsDelegate<AetherLocalizations> {
  const _AetherLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'zh';

  @override
  Future<AetherLocalizations> load(Locale locale) =>
      SynchronousFuture<AetherLocalizations>(
        locale.languageCode == 'zh'
            ? const _ZhAetherLocalizations()
            : const DefaultAetherLocalizations(),
      );

  @override
  bool shouldReload(_AetherLocalizationsDelegate old) => false;
}
