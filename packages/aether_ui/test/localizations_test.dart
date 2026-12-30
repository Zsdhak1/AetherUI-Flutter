import 'dart:async';

import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _CustomJaLocalizations extends DefaultAetherLocalizations {
  const _CustomJaLocalizations();

  @override
  String get windowMinimizeLabel => '最小化';

  @override
  String get windowMaximizeLabel => '最大化';

  @override
  String get windowRestoreLabel => '元に戻す';

  @override
  String get windowCloseLabel => '閉じる';

  @override
  String get confirmLabel => '確認';

  @override
  String get cancelLabel => 'キャンセル';
}

class _CustomJaDelegate extends LocalizationsDelegate<AetherLocalizations> {
  const _CustomJaDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ja';

  @override
  Future<AetherLocalizations> load(Locale locale) =>
      SynchronousFuture<AetherLocalizations>(const _CustomJaLocalizations());

  @override
  bool shouldReload(_CustomJaDelegate old) => false;
}

class _AnyLocaleMaterialDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _AnyLocaleMaterialDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture<MaterialLocalizations>(
        const DefaultMaterialLocalizations(),
      );

  @override
  bool shouldReload(_AnyLocaleMaterialDelegate old) => false;
}

Widget _localizedApp({
  required Locale locale,
  required Widget home,
  List<LocalizationsDelegate<dynamic>>? delegates,
}) {
  final theme = AetherThemeData();
  return MaterialApp(
    theme: ThemeData.light(),
    home: Builder(
      builder: (context) => Localizations.override(
        context: context,
        locale: locale,
        delegates: <LocalizationsDelegate<dynamic>>[
          ...?delegates,
          if (delegates == null) AetherLocalizations.delegate,
          const _AnyLocaleMaterialDelegate(),
        ],
        child: AetherTheme(
          data: theme,
          child: AetherOverlayHost(
            child: Scaffold(body: Center(child: home)),
          ),
        ),
      ),
    ),
  );
}

Widget _minimalWidgetsApp({required Widget home}) {
  final theme = AetherThemeData();
  return WidgetsApp(
    color: const Color(0xFF000000),
    builder: (context, child) => AetherTheme(
      data: theme,
      child: AetherOverlayHost(child: child!),
    ),
    onGenerateRoute: (_) =>
        PageRouteBuilder<void>(pageBuilder: (_, _, _) => home),
  );
}

void main() {
  group('AetherLocalizations.delegate', () {
    test('supports en and zh and loads synchronously', () async {
      expect(
        AetherLocalizations.delegate.isSupported(const Locale('en')),
        isTrue,
      );
      expect(
        AetherLocalizations.delegate.isSupported(const Locale('zh')),
        isTrue,
      );
      expect(
        AetherLocalizations.delegate.isSupported(const Locale('zh', 'CN')),
        isTrue,
      );
      expect(
        AetherLocalizations.delegate.isSupported(const Locale('fr')),
        isFalse,
      );

      final enFuture = AetherLocalizations.delegate.load(const Locale('en'));
      expect(enFuture, isA<SynchronousFuture<AetherLocalizations>>());
      final en = await enFuture;
      expect(en.confirmLabel, 'Confirm');
      expect(en.cancelLabel, 'Cancel');
      expect(en.formatMonthYear(DateTime(2026, 12)), 'December 2026');

      final zhFuture = AetherLocalizations.delegate.load(const Locale('zh'));
      expect(zhFuture, isA<SynchronousFuture<AetherLocalizations>>());
      final zh = await zhFuture;
      expect(zh.confirmLabel, '确认');
      expect(zh.cancelLabel, '取消');
      expect(zh.formatMonthYear(DateTime(2026, 12)), '2026年12月');
      expect(zh.narrowWeekdays, const <String>[
        '日',
        '一',
        '二',
        '三',
        '四',
        '五',
        '六',
      ]);
      expect(zh.shortMonths.first, '1月');
      expect(zh.shortMonths.last, '12月');
    });

    testWidgets('of(context) falls back safely to English without delegate', (
      tester,
    ) async {
      late AetherLocalizations resolved;
      await tester.pumpWidget(
        _minimalWidgetsApp(
          home: Builder(
            builder: (context) {
              resolved = AetherLocalizations.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(resolved, isA<DefaultAetherLocalizations>());
      expect(resolved.confirmLabel, 'Confirm');
      expect(resolved.modalBarrierDismissLabel, 'Dismiss');
    });
  });

  group('WidgetsApp host without MaterialLocalizations', () {
    testWidgets('showAetherDialog renders without MaterialLocalizations', (
      tester,
    ) async {
      await tester.pumpWidget(
        _minimalWidgetsApp(
          home: Builder(
            builder: (context) => AetherButton(
              label: 'Open Dialog',
              onPressed: () {
                unawaited(
                  showAetherDialog<void>(
                    context: context,
                    header: const Text('Plain Dialog'),
                    body: const Text('Dialog Body'),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Plain Dialog'), findsOneWidget);
      expect(find.text('Dialog Body'), findsOneWidget);
    });

    testWidgets(
      'showAetherBottomSheet and showAetherActionSheet render without MaterialLocalizations',
      (tester) async {
        await tester.pumpWidget(
          _minimalWidgetsApp(
            home: Builder(
              builder: (context) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AetherButton(
                    label: 'Open Bottom Sheet',
                    onPressed: () {
                      unawaited(
                        showAetherBottomSheet<void>(
                          context: context,
                          builder: (_) => const Text('Sheet Content'),
                        ),
                      );
                    },
                  ),
                  AetherButton(
                    label: 'Open Action Sheet',
                    onPressed: () {
                      unawaited(
                        showAetherActionSheet<String>(
                          context: context,
                          title: 'Choose',
                          items: const <AetherActionSheetItem>[
                            AetherActionSheetItem('Item A', value: 'a'),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Bottom Sheet'));
        await tester.pumpAndSettle();
        expect(find.text('Sheet Content'), findsOneWidget);

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Action Sheet'));
        await tester.pumpAndSettle();
        expect(find.text('Item A'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
      },
    );

    testWidgets('AetherDateTimePicker renders without MaterialLocalizations', (
      tester,
    ) async {
      await tester.pumpWidget(
        _minimalWidgetsApp(
          home: Center(
            child: SizedBox(
              width: 280,
              child: AetherDateTimePicker(
                value: DateTime(2026, 5, 15, 9, 30),
                use24Hour: false,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(AetherDateTimePicker));
      await tester.pumpAndSettle();

      expect(find.text('May 2026'), findsOneWidget);
      expect(find.text('Hour'), findsOneWidget);
      expect(find.text('Minute'), findsOneWidget);
      expect(find.text('Period'), findsOneWidget);
      expect(find.text('AM'), findsOneWidget);
      expect(find.text('PM'), findsOneWidget);
      expect(find.text('Now'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });
  });

  group('Simplified Chinese (zh) localization', () {
    testWidgets(
      'AetherDateTimePicker renders Chinese calendar and time labels',
      (tester) async {
        await tester.pumpWidget(
          _localizedApp(
            locale: const Locale('zh'),
            home: SizedBox(
              width: 280,
              child: AetherDateTimePicker(
                value: DateTime(2026, 5, 15, 9, 30),
                use24Hour: false,
                showSeconds: true,
                onChanged: (_) {},
              ),
            ),
          ),
        );

        await tester.tap(find.byType(AetherDateTimePicker));
        await tester.pumpAndSettle();

        expect(find.text('2026年5月'), findsOneWidget);
        expect(find.text('日'), findsOneWidget);
        expect(find.text('一'), findsOneWidget);
        expect(find.text('时'), findsOneWidget);
        expect(find.text('分'), findsOneWidget);
        expect(find.text('秒'), findsOneWidget);
        expect(find.text('时段'), findsOneWidget);
        expect(find.text('上午'), findsOneWidget);
        expect(find.text('下午'), findsOneWidget);
        expect(find.text('此刻'), findsOneWidget);
        expect(find.text('完成'), findsOneWidget);
        expect(find.bySemanticsLabel('上一个'), findsOneWidget);
        expect(find.bySemanticsLabel('下一个'), findsOneWidget);

        // Switch to month grid and verify localized short months.
        await tester.tap(find.text('2026年5月'));
        await tester.pumpAndSettle();
        expect(find.text('1月'), findsOneWidget);
        expect(find.text('12月'), findsOneWidget);
      },
    );

    testWidgets(
      'AetherMenu, AetherComboBox, AetherDropZone, and AetherKeySequenceRecorder localize visible text',
      (tester) async {
        final menuController = AetherOverlayController();
        await tester.pumpWidget(
          _localizedApp(
            locale: const Locale('zh'),
            home: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                AetherMenu(
                  controller: menuController,
                  items: const <AetherMenuEntry>[],
                  trigger: (_, open) =>
                      AetherButton(label: 'Menu', onPressed: open),
                ),
                SizedBox(
                  width: 240,
                  child: AetherComboBox<String>(
                    items: const <String>['A', 'B'],
                    onChanged: (_) {},
                  ),
                ),
                const SizedBox(
                  width: 280,
                  child: AetherDropZone(acceptedExtensions: <String>['png']),
                ),
                const SizedBox(width: 280, child: AetherKeySequenceInput()),
              ],
            ),
          ),
        );

        expect(find.text('请选择'), findsOneWidget);
        expect(find.text('拖放文件或点击浏览'), findsOneWidget);
        expect(find.text('点击录制'), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('录制快捷键')), findsOneWidget);

        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        expect(find.text('无匹配项'), findsOneWidget);
      },
    );

    testWidgets('controls and data table localize Semantics labels in zh', (
      tester,
    ) async {
      await tester.pumpWidget(
        _localizedApp(
          locale: const Locale('zh'),
          home: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              const SizedBox(
                width: 240,
                child: AetherTextField(password: true, clearable: true),
              ),
              AetherTag(label: '标签', onClose: () {}),
              AetherSlider(
                value: 0.5,
                defaultValue: 0.25,
                showValueLabel: true,
                onChanged: (_) {},
              ),
              AetherRangeSlider(
                values: const RangeValues(0.2, 0.8),
                onChanged: (_) {},
              ),
              const AetherText('Copy me', copyable: true),
            ],
          ),
        ),
      );

      expect(find.bySemanticsLabel('显示密码'), findsOneWidget);
      expect(find.bySemanticsLabel('移除 标签'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('重置为')), findsOneWidget);
      expect(find.bySemanticsLabel('下限'), findsOneWidget);
      expect(find.bySemanticsLabel('上限'), findsOneWidget);
      expect(find.bySemanticsLabel('复制'), findsOneWidget);
    });
  });

  group('Window captions decoupled from English strings', () {
    for (final (
          String caseName,
          Locale locale,
          List<LocalizationsDelegate<dynamic>> delegates,
          String expectedMin,
          String expectedMax,
          String expectedClose,
        )
        in [
          (
            'English',
            const Locale('en'),
            const <LocalizationsDelegate<dynamic>>[
              AetherLocalizations.delegate,
              DefaultMaterialLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            'Minimize',
            'Maximize',
            'Close',
          ),
          (
            'Simplified Chinese',
            const Locale('zh'),
            const <LocalizationsDelegate<dynamic>>[
              AetherLocalizations.delegate,
              DefaultMaterialLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            '最小化',
            '最大化',
            '关闭',
          ),
          (
            'Custom Japanese',
            const Locale('ja'),
            const <LocalizationsDelegate<dynamic>>[
              _CustomJaDelegate(),
              AetherLocalizations.delegate,
              DefaultMaterialLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            '最小化',
            '最大化',
            '閉じる',
          ),
        ]) {
      testWidgets(
        'close hover red styling and glyph painting work in $caseName',
        (tester) async {
          await tester.pumpWidget(
            _localizedApp(
              locale: locale,
              delegates: delegates,
              home: SizedBox(
                width: 600,
                child: AetherTitleBar(
                  onMinimize: () {},
                  onToggleMaximize: () {},
                  onClose: () {},
                ),
              ),
            ),
          );

          expect(find.bySemanticsLabel(expectedMin), findsOneWidget);
          expect(find.bySemanticsLabel(expectedMax), findsOneWidget);
          final closeFinder = find.bySemanticsLabel(expectedClose);
          expect(closeFinder, findsOneWidget);

          final gesture = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await gesture.addPointer(location: Offset.zero);
          addTearDown(gesture.removePointer);
          await gesture.moveTo(tester.getCenter(closeFinder));
          await tester.pumpAndSettle();

          final coloredBoxes = tester
              .widgetList<ColoredBox>(
                find.descendant(
                  of: closeFinder,
                  matching: find.byType(ColoredBox),
                ),
              )
              .toList();
          expect(
            coloredBoxes.any((b) => b.color == const Color(0xffc42b1c)),
            isTrue,
            reason:
                'Close caption must turn destructive red on hover in $caseName',
          );
        },
      );
    }
  });

  group('Explicit label overrides take precedence in en and zh', () {
    for (final locale in const <Locale>[Locale('en'), Locale('zh')]) {
      testWidgets(
        'confirmText, cancelText, cancelLabel, and clearLabel override defaults in ${locale.languageCode}',
        (tester) async {
          await tester.pumpWidget(
            _localizedApp(
              locale: locale,
              home: Builder(
                builder: (context) => Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    AetherButton(
                      label: 'Open Confirm',
                      onPressed: () {
                        unawaited(
                          showAetherConfirmDialog(
                            context: context,
                            title: 'Delete?',
                            message: 'Are you sure?',
                            confirmText: 'CustomConfirm',
                            cancelText: 'CustomCancel',
                          ),
                        );
                      },
                    ),
                    AetherButton(
                      label: 'Open Sheet',
                      onPressed: () {
                        unawaited(
                          showAetherActionSheet<String>(
                            context: context,
                            cancelLabel: 'CustomSheetCancel',
                            items: const <AetherActionSheetItem>[
                              AetherActionSheetItem('Opt', value: 'opt'),
                            ],
                          ),
                        );
                      },
                    ),
                    SizedBox(
                      width: 260,
                      child: AetherDateTimePicker(
                        value: DateTime(2026, 6, 1),
                        clearable: true,
                        clearLabel: 'CustomDateClear',
                        onClear: () {},
                        onChanged: (_) {},
                      ),
                    ),
                    AetherColorWell(
                      value: const Color(0xFF123456),
                      isDefault: true,
                      clearLabel: 'CustomColorReset',
                      onClear: () {},
                      onChanged: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          );

          // Date picker and color well clearLabel overrides.
          expect(find.bySemanticsLabel('CustomDateClear'), findsOneWidget);
          expect(
            find.bySemanticsLabel(RegExp('CustomColorReset')),
            findsOneWidget,
          );
          await tester.tap(find.byType(AetherColorWell));
          await tester.pumpAndSettle();
          expect(find.text('CustomColorReset'), findsOneWidget);
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();

          // Confirm dialog overrides.
          await tester.tap(find.text('Open Confirm'));
          await tester.pumpAndSettle();
          expect(find.text('CustomConfirm'), findsOneWidget);
          expect(find.text('CustomCancel'), findsOneWidget);
          await tester.tap(find.text('CustomCancel'));
          await tester.pumpAndSettle();

          // Action sheet cancelLabel override.
          await tester.tap(find.text('Open Sheet'));
          await tester.pumpAndSettle();
          expect(find.text('CustomSheetCancel'), findsOneWidget);
        },
      );
    }
  });
}
