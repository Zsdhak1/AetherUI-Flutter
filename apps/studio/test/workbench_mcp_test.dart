import 'dart:convert';

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/main.dart' show chinese;
import 'package:aether_ui/aether_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _newWidgetTypes = [
  'topBar',
  'navRail',
  'tabBar',
  'breadcrumb',
  'dataTable',
  'treeView',
  'listItem',
  'settingRow',
  'floatingBar',
  'emptyState',
  'radio',
  'rangeSlider',
];

void main() {
  group('12 workbench widgets catalog, validation, round-trip and runtime', () {
    test('catalog exposes 36 widgets with flat primitive props and inspector labels', () {
      expect(catalog.length, 36);
      for (final type in _newWidgetTypes) {
        expect(catalog.containsKey(type), isTrue, reason: 'Missing $type');
        final layer = Layer(type);
        for (final entry in layer.p.entries) {
          expect(
            entry.value is String || entry.value is num || entry.value is bool,
            isTrue,
            reason: '$type.${entry.key} must be a flat primitive',
          );
        }
        for (final propKey in catalog[type]!.props.keys) {
          expect(
            chinese.containsKey(propKey),
            isTrue,
            reason: 'Missing Chinese inspector label for $type.$propKey',
          );
          for (final choice in choices(propKey, type)) {
            if (propKey == 'icon' || choice.isEmpty) continue;
            expect(
              chinese.containsKey(choice),
              isTrue,
              reason: 'Missing Chinese enum label for $propKey=$choice',
            );
          }
        }
      }
    });

    test('choices and Layer.check validate all 12 new workbench widgets', () {
      expect(
        choices('variant', 'topBar'),
        AetherTopAppBarVariant.values.map((e) => e.name).toList(),
      );
      expect(
        choices('selectionMode', 'dataTable'),
        AetherSelectionMode.values.map((e) => e.name).toList(),
      );
      expect(choices('icon', 'topBar').first, '');
      expect(choices('icon', 'listItem').first, '');
      expect(choices('icon', 'settingRow').first, '');
      expect(choices('icon', 'emptyState').first, '');

      expect(
        () => Layer('topBar', props: {'variant': 'invalid'}),
        throwsFormatException,
      );
      expect(
        () => Layer('topBar', props: {'actions': 'notAnIcon'}),
        throwsFormatException,
      );
      expect(
        () => Layer('navRail', props: {'text': 'OnlyOne'}),
        throwsFormatException,
      );
      expect(
        () => Layer('navRail', props: {'index': 5}),
        throwsFormatException,
      );
      expect(
        () => Layer('navRail', props: {'icons': 'badIcon'}),
        throwsFormatException,
      );
      expect(
        () => Layer('tabBar', props: {'text': 'Solo'}),
        throwsFormatException,
      );
      expect(
        () => Layer('breadcrumb', props: {'text': 'A||B'}),
        throwsFormatException,
      );
      expect(
        () => Layer('dataTable', props: {'columns': ''}),
        throwsFormatException,
      );
      expect(
        () => Layer('dataTable', props: {'selectionMode': 'invalid'}),
        throwsFormatException,
      );
      expect(
        () => Layer('dataTable', props: {'rowHeight': 10}),
        throwsFormatException,
      );
      expect(
        () => Layer('treeView', props: {'items': '   \n  '}),
        throwsFormatException,
      );
      expect(
        () => Layer('floatingBar', props: {'icons': 'bogusIcon'}),
        throwsFormatException,
      );
      expect(
        () => Layer('rangeSlider', props: {'start': 0.8, 'end': 0.2}),
        throwsFormatException,
      );
      expect(
        () => Layer('rangeSlider', props: {'start': -0.1, 'end': 0.5}),
        throwsFormatException,
      );
    });

    test(
      'all 12 new widgets round-trip through Design.parse and exportDart',
      () {
        final page = Sheet(
          '工作台',
          width: 1440,
          height: 960,
          layers: [
            for (final (i, type) in _newWidgetTypes.indexed)
              Layer(type, props: {'x': (i % 3) * 320.0, 'y': (i ~/ 3) * 200.0}),
          ],
        );
        final doc = Design(pages: [page]);
        final parsed = Design.parse(jsonDecode(doc.encode()));
        expect(parsed.pages.single.layers.map((l) => l.type), _newWidgetTypes);

        final editor = Editor(parsed);
        final dart = editor.exportDart();
        for (final type in _newWidgetTypes) {
          expect(dart, contains('"type": "$type"'));
        }
        expect(dart, contains('DesignPlayer'));
      },
    );

    testWidgets(
      'all 12 new widgets render their real aether_ui widgets in DesignSurface',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(1600, 1200);
        addTearDown(t.view.reset);

        final page = Sheet(
          'Workbench',
          width: 1440,
          height: 1080,
          layers: [
            Layer('topBar', props: {'x': 0, 'y': 0, 'w': 1440, 'h': 64}),
            Layer('navRail', props: {'x': 0, 'y': 64, 'w': 220, 'h': 500}),
            Layer('tabBar', props: {'x': 240, 'y': 76, 'w': 420, 'h': 48}),
            Layer('breadcrumb', props: {'x': 700, 'y': 76, 'w': 360, 'h': 44}),
            Layer('dataTable', props: {'x': 240, 'y': 140, 'w': 560, 'h': 260}),
            Layer('treeView', props: {'x': 820, 'y': 140, 'w': 280, 'h': 260}),
            Layer('listItem', props: {'x': 240, 'y': 420, 'w': 320, 'h': 76}),
            Layer('settingRow', props: {'x': 580, 'y': 420, 'w': 360, 'h': 76}),
            Layer(
              'floatingBar',
              props: {'x': 240, 'y': 520, 'w': 240, 'h': 48},
            ),
            Layer(
              'emptyState',
              props: {'x': 820, 'y': 520, 'w': 360, 'h': 240},
            ),
            Layer('radio', props: {'x': 240, 'y': 590, 'w': 152, 'h': 44}),
            Layer(
              'rangeSlider',
              props: {'x': 420, 'y': 590, 'w': 240, 'h': 48},
            ),
          ],
        );
        final doc = Design(pages: [page]);
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FittedBox(
                fit: BoxFit.contain,
                child: DesignSurface(design: doc, page: page),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();

        expect(find.byType(AetherTopAppBar), findsOneWidget);
        expect(find.byType(AetherNavigationRail), findsOneWidget);
        expect(find.byType(AetherTabBar), findsOneWidget);
        expect(find.byType(AetherBreadcrumbBar), findsOneWidget);
        expect(find.byType(AetherDataTable<List<String>>), findsOneWidget);
        expect(find.byType(AetherTreeView<String>), findsOneWidget);
        // Both listItem and settingRow render an AetherListItem internally.
        expect(find.byType(AetherListItem), findsNWidgets(2));
        expect(find.byType(AetherSettingRow), findsOneWidget);
        expect(find.byType(AetherFloatingBar), findsOneWidget);
        expect(find.byType(AetherEmptyState), findsOneWidget);
        expect(find.byType(AetherRadioButton<bool>), findsOneWidget);
        expect(find.byType(AetherRangeSlider), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  });

  group('Multi-page editing and review-gated theme/resizePage', () {
    test(
      'apply with pageId edits non-active page without disturbing active page',
      () {
        final p1 = Sheet(
          '主页',
          id: 'p1',
          layers: [Layer('text', id: 't1')],
        );
        final p2 = Sheet('设置页', id: 'p2');
        final e = Editor(Design(pages: [p1, p2]))..reviewAI = false;
        e.select(['t1']);

        e.apply(
          [
            {
              'op': 'add',
              'type': 'settingRow',
              'props': {'text': '主题设置', 'x': 40, 'y': 40},
            },
          ],
          ai: true,
          expected: e.token,
          pageId: 'p2',
        );
        expect(e.pending, isNull);
        expect(e.page.id, 'p1');
        expect(e.current.selection, {'t1'});
        expect(e.current.doc.pages[1].layers.single.type, 'settingRow');

        expect(
          () => e.apply(
            [
              {'op': 'add', 'type': 'text'},
            ],
            ai: true,
            expected: e.token,
            pageId: 'missing',
          ),
          throwsFormatException,
        );
      },
    );

    test('AI theme and resizePage always require review even when reviewAI is false', () {
      final p1 = Sheet('主页', id: 'p1', width: 1280, height: 720);
      final e = Editor(Design(pages: [p1]))..reviewAI = false;

      e.apply(
        [
          {'op': 'theme', 'seed': '#099573', 'dark': true},
        ],
        ai: true,
        expected: e.token,
      );
      expect(e.pending, isNotNull);
      expect(e.current.doc.dark, isFalse);
      expect(e.visible.doc.dark, isTrue);
      expect(e.visible.doc.seed, '#099573');
      e.decide(true);
      expect(e.pending, isNull);
      expect(e.current.doc.dark, isTrue);
      expect(e.current.doc.seed, '#099573');

      e.apply(
        [
          {
            'op': 'resizePage',
            'width': 1440,
            'height': 900,
            'background': '#17243C',
          },
        ],
        ai: true,
        expected: e.token,
      );
      expect(e.pending, isNotNull);
      expect(e.current.page.width, 1280);
      expect(e.visible.page.width, 1440);
      e.decide(false);
      expect(e.current.page.width, 1280);
      expect(e.current.page.background, '');
    });
  });

  group('Extended Editor.issues WCAG contrast, hit-target and navigation audits', () {
    test(
      'detects normal text < 4.5:1 and large text < 3.0:1 with panel backdrop',
      () {
        final page = Sheet(
          '对比度测试',
          id: 'p1',
          background: '#FFFFFF',
          layers: [
            // #888888 on #FFFFFF has contrast ~3.54:1: fails normal (4.5), passes large (3.0).
            Layer(
              'text',
              props: {
                'name': '正文字体偏浅',
                'text': '正文',
                'font': 16,
                'color': '#888888',
                'x': 20,
                'y': 20,
                'w': 160,
                'h': 32,
              },
            ),
            Layer(
              'text',
              props: {
                'name': '大号字体达标',
                'text': '大标题',
                'font': 24,
                'color': '#888888',
                'x': 20,
                'y': 70,
                'w': 160,
                'h': 40,
              },
            ),
            // #AAAAAA on #FFFFFF has contrast ~2.32:1: fails large text (3.0).
            Layer(
              'text',
              props: {
                'name': '大号字体偏浅',
                'text': '大标题浅',
                'font': 26,
                'color': '#AAAAAA',
                'x': 20,
                'y': 130,
                'w': 160,
                'h': 40,
              },
            ),
            // Dark panel with white text on top -> high contrast, should pass.
            Layer(
              'panel',
              props: {
                'name': '深色卡片',
                'color': '#17243C',
                'x': 220,
                'y': 20,
                'w': 240,
                'h': 100,
              },
            ),
            Layer(
              'text',
              props: {
                'name': '深底白字',
                'text': '清晰文字',
                'font': 16,
                'color': '#FFFFFF',
                'x': 240,
                'y': 40,
                'w': 160,
                'h': 32,
              },
            ),
          ],
        );
        final e = Editor(Design(pages: [page]));
        final warnings = e.issues();
        expect(
          warnings.any((w) => w.contains('正文字体偏浅') && w.contains('对比度不足')),
          isTrue,
        );
        expect(
          warnings.any((w) => w.contains('大号字体达标') && w.contains('对比度不足')),
          isFalse,
        );
        expect(
          warnings.any((w) => w.contains('大号字体偏浅') && w.contains('对比度不足')),
          isTrue,
        );
        expect(
          warnings.any((w) => w.contains('深底白字') && w.contains('对比度不足')),
          isFalse,
        );
      },
    );

    test('flags interactive controls smaller than 24x24 dp', () {
      final page = Sheet(
        '点击区域',
        id: 'p1',
        layers: [
          Layer(
            'iconButton',
            props: {'name': '过小按钮', 'x': 20, 'y': 20, 'w': 20, 'h': 20},
          ),
          Layer(
            'button',
            props: {'name': '正常按钮', 'x': 80, 'y': 20, 'w': 120, 'h': 44},
          ),
          Layer(
            'divider',
            props: {'name': '分割线', 'x': 20, 'y': 100, 'w': 240, 'h': 12},
          ),
        ],
      );
      final e = Editor(Design(pages: [page]));
      final warnings = e.issues();
      expect(
        warnings.any((w) => w.contains('过小按钮') && w.contains('24×24')),
        isTrue,
      );
      expect(
        warnings.any((w) => w.contains('正常按钮') && w.contains('24×24')),
        isFalse,
      );
      expect(
        warnings.any((w) => w.contains('分割线') && w.contains('24×24')),
        isFalse,
      );
    });

    test('flags broken target links and unreachable pages across document', () {
      final p1 = Sheet(
        '首页',
        id: 'p1',
        layers: [
          Layer(
            'button',
            props: {'name': '去第二页', 'x': 20, 'y': 20, 'target': 'p2'},
          ),
        ],
      );
      final p2 = Sheet('第二页', id: 'p2');
      final p3 = Sheet('孤岛页', id: 'p3');
      final e = Editor(Design(pages: [p1, p2, p3]));

      final unreachableWarnings = e.issues();
      expect(
        unreachableWarnings.any((w) => w.contains('孤岛页') && w.contains('不可达')),
        isTrue,
      );
      expect(
        unreachableWarnings.any((w) => w.contains('第二页') && w.contains('不可达')),
        isFalse,
      );

      // Mutate a dangling target directly to simulate a corrupted link.
      p2.layers.add(
        Layer(
          'button',
          props: {'name': '坏链按钮', 'x': 20, 'y': 20, 'target': 'ghost_page'},
        ),
      );
      final brokenWarnings = e.issues(pageId: 'p2');
      expect(
        brokenWarnings.any(
          (w) => w.contains('坏链按钮') && w.contains('ghost_page'),
        ),
        isTrue,
      );
    });
  });
}
