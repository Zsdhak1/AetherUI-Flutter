import 'dart:io';
import 'dart:ui' as ui;

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_window/aether_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallery/data_pickers.dart';
import 'package:gallery/main.dart';
import 'package:gallery/mobile_media.dart';
import 'package:gallery/primitives.dart';
import 'package:gallery/sections.dart';
import 'package:material_ui/material_ui.dart';

import 'public_api_test.dart' show componentChecks;

const capture = bool.fromEnvironment('CAPTURE');

Future<void> loadGalleryFonts() async {
  for (final (family, file) in [
    ('Segoe UI Variable Text', 'SegUIVar.ttf'),
    ('Roboto', 'segoeui.ttf'),
    ('Cascadia Mono', 'consola.ttf'),
    ('monospace', 'consola.ttf'),
  ]) {
    final bytes = await File('${Platform.environment["WINDIR"]}/Fonts/$file')
        .readAsBytes();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
  for (final suffix in ['', 'Filled']) {
    final name =
        'MaterialSymbolsRounded${suffix.isEmpty ? "" : "-Filled"}-Subset.ttf';
    await (FontLoader('packages/aether_ui/AetherRounded$suffix')
          ..addFont(rootBundle.load('packages/aether_ui/assets/fonts/$name')))
        .load();
  }
}

Future<void> jump(WidgetTester tester, String title) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  final field = find.descendant(
    of: find.byType(AetherMorphingPopup),
    matching: find.byType(EditableText),
  );
  await tester.enterText(field, title);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
}

void main() {
  testWidgets('Playground compares live controls and keeps the selection', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 720);
    addTearDown(t.view.reset);
    if (capture) await t.runAsync(loadGalleryFonts);
    const page = ValueKey('playground-boundary');
    await t.pumpWidget(const RepaintBoundary(key: page, child: Gallery()));
    await t.pumpAndSettle();
    await jump(t, 'Playground');
    await t.pumpAndSettle();
    Finder key(String s) => find.byKey(ValueKey(s));
    Future<void> tap(String s) async {
      await t.ensureVisible(key(s));
      await t.pumpAndSettle();
      await t.tap(key(s));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    final raised = key('lift-track'), original = key('original-track');
    expect(raised, findsOneWidget);
    await tap('Dynamic lift');
    expect(original, findsOneWidget);
    await tap('compare');
    expect(
      t.widget<AetherSegmentedControl<int>>(original).dynamicLift,
      isFalse,
    );
    expect(t.widget<AetherSegmentedControl<int>>(raised).dynamicLift, isTrue);
    final start = t.getCenter(raised);
    final mouse = await t.startGesture(start, kind: ui.PointerDeviceKind.mouse);
    await t.pump(const Duration(milliseconds: 120));
    await mouse.moveBy(const Offset(35, 0));
    await t.pump(const Duration(milliseconds: 16));
    await mouse.moveBy(const Offset(74, 0));
    await t.pump(const Duration(milliseconds: 85));
    Future<void> snapshot(String name) async {
      if (!capture) return;
      final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(page));
      await t.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('../../docs/gallery_$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await snapshot('lift_drag');
    await mouse.up();
    await t.pumpAndSettle();
    for (final f in [original, raised]) {
      expect(t.widget<AetherSegmentedControl<int>>(f).value, 2);
    }
    await tap('compare');
    for (final name in [
      'button',
      'toggle',
      'input',
      'menu',
      'shape',
      'segments',
    ]) {
      await tap('choose-$name');
      if (name == 'shape') await snapshot('expressive');
    }
    expect(t.widget<AetherSegmentedControl<int>>(original).value, 2);
    await tap('Enabled');
    expect(t.widget<AetherSegmentedControl<int>>(original).onChanged, isNull);
    await t.tap(find.byTooltip('Reset samples'));
    await t.pumpAndSettle();
    expect(t.widget<AetherSegmentedControl<int>>(raised).value, 1);
    await t.tap(find.text('Touch'));
    await t.pumpAndSettle();
    for (final width in [1110, 1100, 1024, 900, 840, 600, 390, 320, 1280]) {
      t.view.physicalSize = Size(width.toDouble(), 720);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: 'Touch at $width');
      expect(raised, findsOneWidget);
    }
  });

  testWidgets('Scene library compact clip beside Playback', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1015, 900);
    addTearDown(t.view.reset);
    if (capture) await t.runAsync(loadGalleryFonts);
    const key = ValueKey('scene row');
    final data = AetherThemeData();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: data.toThemeData(),
          home: AetherTheme(
            data: data,
            child: AetherOverlayHost(
              child: MobileMediaPage(
                focus: GallerySection.media,
                onBack: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final pane = find.byType(AetherPageStack);
    final title = find.descendant(
      of: pane,
      matching: find.text('Northern lights'),
    );
    expect(t.getSize(pane).width, lessThan(600));
    expect(
      t.getTopLeft(find.text('Playback')).dx,
      greaterThan(t.getTopRight(pane).dx),
    );
    final top = t.getTopLeft(pane).dy.round() - 66;
    final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
    Future<ui.Image?> snapshot() => t.runAsync(() => boundary.toImage());
    await t.tap(title);
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    final back = find.descendant(
      of: pane,
      matching: find.byWidgetPredicate(
        (w) => w is AetherIconButton && w.semanticLabel == 'Back',
      ),
    );
    expect(
      t.getCenter(back).dx,
      inExclusiveRange(t.getTopLeft(pane).dx, t.getTopRight(pane).dx),
    );
    final mid = capture ? await snapshot() : null;
    await t.pumpAndSettle();
    expect(title, findsOneWidget);
    expect(
      find.descendant(of: pane, matching: find.byType(AetherListItem)),
      findsNothing,
    );
    if (mid != null) {
      await t.runAsync(() async {
        final end = await boundary.toImage();
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        final source = Rect.fromLTWH(0, top.toDouble(), 1015, 359);
        for (final (i, frame) in [mid, end].indexed) {
          canvas.drawImageRect(
            frame,
            source,
            Rect.fromLTWH(0, i * 359.0, 1015, 359),
            Paint(),
          );
        }
        final picture = recorder.endRecording();
        final strip = await picture.toImage(1015, 718);
        final bytes = await strip.toByteData(format: ui.ImageByteFormat.png);
        await File('../../docs/fix_pagestack_clip.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        strip.dispose();
        picture.dispose();
        mid.dispose();
        end.dispose();
      });
    }
    await t.tap(back);
    await t.pumpAndSettle();
    expect(back, findsNothing);
    expect(title.hitTestable(), findsOneWidget);
  });
  for (final width in [390, 1440]) {
    testWidgets('M5 catalog at $width dp', (tester) async {
      final compact = width == 390;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), compact ? 844 : 900);
      debugDefaultTargetPlatformOverride = compact
          ? TargetPlatform.android
          : TargetPlatform.windows;
      addTearDown(() {
        tester.view.reset();
        debugDefaultTargetPlatformOverride = null;
      });
      if (capture) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('M5');
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: Gallery(window: compact ? null : AetherWindowController()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(compact ? AetherNavigationBar : AetherNavigationRail),
        findsOneWidget,
      );
      if (capture) {
        for (final name in compact ? ['compact'] : ['dark', 'light']) {
          if (name == 'light') {
            await tester.tap(find.byTooltip('Light mode'));
            await tester.pumpAndSettle();
          }
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(key),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File('../../docs/gallery_material_$name.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      }
      final model = tester
          .widget<AetherCommandPalette>(find.byType(AetherCommandPalette))
          .model;
      expect(model.search()['Gallery'], hasLength(8));
      final missing = Map.of(componentChecks);
      void collect() {
        for (final widget in tester.allWidgets) {
          missing.removeWhere((_, matches) => matches(widget));
          if (widget is AetherMenu) {
            for (final entry in widget.items) {
              missing.removeWhere((_, matches) => matches(entry));
            }
          }
        }
      }

      for (final item in model.search()['Sections']!) {
        await jump(tester, item.title);
        if (item.title == 'Progress & alerts') {
          await tester.ensureVisible(find.text('success'));
          await tester.pump();
          await tester.tap(find.text('success'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }
        collect();
        if (item.title == 'Data & color' || item.title == 'Gestures & media') {
          final view = find
              .descendant(
                of: find.byType(
                  item.title == 'Data & color'
                      ? DataPickersPage
                      : MobileMediaPage,
                ),
                matching: find.byType(ListView),
              )
              .first;
          final scroll = tester.state<ScrollableState>(
            find.descendant(of: view, matching: find.byType(Scrollable)).first,
          );
          for (int i = 0; i < 5 && scroll.position.extentAfter > 0; i++) {
            scroll.position.jumpTo(
              scroll.position.pixels +
                  scroll.position.extentAfter.clamp(0, 400),
            );
            await tester.pump();
            collect();
          }
        }
        final shell = tester.widget<AetherAppShell>(
          find.byType(AetherAppShell).first,
        );
        final category = model.search()['Gallery']!.indexWhere(
          (e) => e.title == item.subtitle,
        );
        expect(shell.selectedIndex, compact && category > 2 ? 3 : category);
        if (find.byType(AetherTabBar).evaluate().isNotEmpty) {
          final tabs = tester.widget<AetherTabBar>(
            find.byType(AetherTabBar).first,
          );
          expect(tabs.tabs[tabs.selectedIndex].label, item.title);
        }
        expect(tester.takeException(), isNull);
      }
      // Only compact layouts instantiate the inner PageStack.
      missing.remove(compact ? AetherNavigationRail : AetherNavigationBar);
      if (!compact) missing.remove(AetherPageStack);
      expect(missing.keys, isEmpty);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets(
    'M5 Studio switches rendering, viewport, insets and live telemetry',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const Gallery());
      await jump(tester, 'Theme & Motion');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reverse target'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(find.textContaining('1 active'), findsOneWidget);
      await tester.tap(find.text('Pause'));
      await tester.pump();
      expect(find.textContaining('1 paused'), findsOneWidget);
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      expect(find.textContaining('0 active'), findsOneWidget);
      for (final label in [
        'Reduce transparency',
        'Force Canvas fallback',
        '390 dp',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      expect(find.byType(AetherNavigationBar), findsOneWidget);
      expect(
        tester
            .widget<AetherShaderScope>(find.byType(AetherShaderScope))
            .forceFallback,
        isTrue,
      );
      final studio = tester.element(find.byType(AetherAppShell));
      expect(AetherTheme.accessibilityOf(studio).reduceTransparency, isTrue);
      expect(AetherTheme.layoutOf(studio).width, 390);
      for (final slider
          in tester
              .widgetList<AetherSlider>(find.byType(AetherSlider))
              .toList()) {
        slider.onChanged!(slider.max / 2);
        await tester.pumpAndSettle();
      }
      expect(AetherTheme.layoutOf(studio).keyboardHeight, 150);
      expect(tester.getTopLeft(find.byType(AetherAppShell)).dy, 32);
      await tester.tap(find.text('Browse'));
      await tester.pumpAndSettle();
      expect(find.byType(AetherMorphingPopup), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    },
  );
  testWidgets('Gallery binds native state, brightness and window coordinates', (
    tester,
  ) async {
    const channel = MethodChannel('gallery.chrome');
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'attach' ? true : null;
    });
    final controller = AetherWindowController(channel: channel);
    await controller.attach();
    await tester.pumpWidget(Gallery(window: controller));
    await tester.pumpAndSettle();
    expect(calls.any((call) => call.method == 'setDarkMode'), isTrue);
    final regions =
        calls.lastWhere((call) => call.method == 'setHitRegions').arguments
            as Map<Object?, Object?>;
    expect(regions['maximizeButtonRect'], [708.0, 0.0, 754.0, 38.0]);
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(
        const MethodCall('stateChanged', {
          'maximized': true,
          'minimized': false,
          'active': true,
          'dpi': 96,
        }),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<AetherTitleBar>(find.byType(AetherTitleBar)).maximized,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    expect(calls.last.method, 'detach');
  });
  for (final width in [390, 1280]) {
    testWidgets('M4-B Mobile & Media at $width dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 910);
      addTearDown(tester.view.reset);
      if (capture) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('M4B');
      await tester.pumpWidget(
        const RepaintBoundary(key: key, child: Gallery()),
      );
      await tester.pumpAndSettle();
      await jump(tester, 'Gestures & media');
      await tester.pumpAndSettle();
      expect(find.byType(AetherCarousel), findsOneWidget);
      if (capture) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            '../../docs/m4b_mobile_media${width == 390 ? '_compact' : ''}.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.ensureVisible(
        find.descendant(
          of: find.byType(AetherActionSheet),
          matching: find.text('Actions'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AetherActionSheet),
          matching: find.text('Actions'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byType(AetherSwipeListItem).first,
        240,
        scrollable: find
            .descendant(
              of: find.byType(AetherListDetailPane).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.byType(AetherListDetailPane), findsOneWidget);
    });
    testWidgets('M4-A Data & Pickers at $width dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 910);
      addTearDown(tester.view.reset);
      if (capture) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('M4A');
      await tester.pumpWidget(
        const RepaintBoundary(key: key, child: Gallery()),
      );
      await tester.pumpAndSettle();
      await jump(tester, 'Data & color');
      await tester.pumpAndSettle();
      expect(find.byType(AetherDataTable<int>), findsOneWidget);
      if (capture && width == 1280) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../../docs/m4a_data_pickers.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.enterText(find.byType(EditableText).first, 'Orbit');
      await tester.pumpAndSettle();
      expect(find.textContaining('12500 rows'), findsOneWidget);
    });
    testWidgets('M3-B Desktop & Chrome at $width dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 860);
      addTearDown(tester.view.reset);
      if (capture) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('M3B');
      await tester.pumpWidget(
        const RepaintBoundary(key: key, child: Gallery()),
      );
      await tester.pumpAndSettle();
      await jump(tester, 'Window chrome');
      await tester.pumpAndSettle();
      expect(find.byType(AetherWindow), findsOneWidget);
      await tester.tap(find.text('Maximized'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AetherTitleBar>(find.byType(AetherTitleBar)).maximized,
        isTrue,
      );
      await tester.tap(find.text('Normal'));
      await tester.pumpAndSettle();
      if (capture && width == 1280) {
        await tester.tap(find.text('Bloom preview'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 550));
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../../docs/m3b_desktop_chrome.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.tap(find.text('Bloom preview'));
        await tester.pumpAndSettle();
      }
      for (final label in ['Show conflict', 'Test validation']) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('reserved'), findsOneWidget);
      expect(find.textContaining('Archive.zip'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  for (final width in [390, 600, 1280]) {
    testWidgets('M3-A Navigation & Shell at $width dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(
        width.toDouble(),
        width == 390 ? 844 : 840,
      );
      debugDefaultTargetPlatformOverride = width == 390
          ? TargetPlatform.android
          : TargetPlatform.windows;
      addTearDown(() {
        tester.view.reset();
        debugDefaultTargetPlatformOverride = null;
      });
      if (capture) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('M3A');
      await tester.pumpWidget(
        const RepaintBoundary(key: key, child: Gallery()),
      );
      await tester.pumpAndSettle();
      await jump(tester, 'Workspace shell');
      await tester.pumpAndSettle();
      expect(
        find.byType(width < 600 ? AetherNavigationBar : AetherNavigationRail),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
      if (capture && width != 600) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            '../../docs/m3a_navigation${width == 390 ? "_compact" : ""}.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.byType(AetherMorphingPopup), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(AetherMorphingPopup), findsNothing);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }
  for (final width in [360, 840, 1280]) {
    testWidgets('M2-B Forms & Feedback at $width dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(
        width.toDouble(),
        width == 1280 ? 760 : 820,
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() {
        tester.view.reset();
        debugDefaultTargetPlatformOverride = null;
      });
      if (capture && width == 1280) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('M2B');
      await tester.pumpWidget(
        const RepaintBoundary(key: key, child: Gallery()),
      );
      await tester.pumpAndSettle();
      await jump(tester, 'Progress & alerts');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 420));
      expect(find.byType(AetherRangeSlider), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (capture && width == 1280) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../../docs/m2b_forms_feedback.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.ensureVisible(find.text('success'));
      await tester.pump();
      await tester.tap(find.text('success'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Changes saved'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final width in [360, 840, 1280]) {
    testWidgets('M2-A Overlays at $width dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(
        width.toDouble(),
        width == 1280 ? 600 : 820,
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() {
        tester.view.reset();
        debugDefaultTargetPlatformOverride = null;
      });
      if (capture && width == 1280) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('M2');
      await tester.pumpWidget(
        const RepaintBoundary(key: key, child: Gallery()),
      );
      await tester.pumpAndSettle();
      await jump(tester, 'Menus & combos');
      await tester.pumpAndSettle();
      expect(find.byType(AetherComboBox<String>), findsNWidgets(3));
      final options = find.text('Options');
      await tester.ensureVisible(options);
      await tester.pumpAndSettle();
      await tester.tap(options);
      await tester.pumpAndSettle();
      expect(find.text('Favorite'), findsOneWidget);
      if (capture && width == 1280) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../../docs/m2a_overlays.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Favorite'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final width in [360, 840, 1280]) {
    testWidgets('M1 Controls at $width dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 820);
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() {
        tester.view.reset();
        debugDefaultTargetPlatformOverride = null;
      });
      if (capture && width == 1280) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('M1');
      await tester.pumpWidget(
        const RepaintBoundary(key: key, child: Gallery()),
      );
      await tester.pumpAndSettle();
      await jump(tester, 'Playback & controls');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      for (final type in [
        AetherButton,
        AetherIconButton,
        AetherExpressiveButton,
        AetherSegmentedControl<int>,
        AetherSlider,
        AetherTextField,
        AetherBadge,
        AetherTag,
        AetherCheckBox,
        AetherRadioButton<int>,
        AetherSwitch,
        AetherDivider,
        AetherCard,
      ]) {
        expect(find.byType(type), findsWidgets);
      }
      for (final suffix in ['', '_light']) {
        if (suffix.isNotEmpty) {
          await tester.tap(find.byTooltip('Light mode'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(
          AetherTheme.colorsOf(tester.element(find.text('Mixer')))
              .scheme
              .brightness,
          suffix.isEmpty ? Brightness.dark : Brightness.light,
        );
        if (capture && width == 1280) {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(key),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1.5);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File('../../docs/m1b_controls$suffix.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      }
      await tester.tap(find.byType(AetherExpressiveButton));
      await tester.pump();
      expect(find.text('Paused'), findsOneWidget);
      await tester.tap(find.text('Live'));
      await tester.pump();
      expect(find.text('90%'), findsOneWidget);
      await tester.ensureVisible(find.text('Save preset'));
      await tester.pump();
      await tester.tap(find.text('Save preset'));
      await tester.pump();
      expect(find.text('Saved'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final width in [360, 840, 1280]) {
    testWidgets('core primitives and live indicator at $width dp', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 816);
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() {
        tester.view.reset();
        debugDefaultTargetPlatformOverride = null;
      });
      if (capture && width == 1280) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('primitives');
      await tester.pumpWidget(
        const RepaintBoundary(key: key, child: Gallery()),
      );
      await tester.pumpAndSettle();
      await jump(tester, 'Primitives');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.descendant(
          of: find.byType(Primitives),
          matching: find.byType(AetherElevationShadow),
        ),
        findsNWidgets(5),
      );
      expect(find.byType(AetherExpressiveShape), findsNWidgets(9));
      expect(
        find.ancestor(
          of: find.text('Focus me'),
          matching: find.byType(AetherFocusRing),
        ),
        findsOneWidget,
      );
      if (width == 1280) {
        // The test binding dispatches key events entirely offscreen.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        Focus.of(tester.element(find.text('Focus me'))).requestFocus();
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(
          find.ancestor(
            of: find.text('Focus me'),
            matching: find.byType(AetherFocusRing),
          ),
          paints
            ..rsuperellipse()
            ..rsuperellipse(strokeWidth: 2),
        );
      }
      final target = find.text('Delete');
      await tester.ensureVisible(target);
      await tester.pump();
      final mouse = await tester.createGesture(
        kind: ui.PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: const Offset(3, 3));
      await mouse.moveTo(tester.getCenter(target));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final controller = tester
          .widget<AetherHoverIndicatorLayer>(
            find.descendant(
              of: find.byType(Primitives),
              matching: find.byType(AetherHoverIndicatorLayer),
            ),
          )
          .controller;
      expect(controller.hoveredIndex, 4);
      expect(controller.lastValidTone, AetherHoverTone.destructive);
      final rect = controller.rect;
      if (capture && width == 1280) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1.5);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../../docs/m1a_primitives.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await mouse.moveTo(const Offset(3, 3));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pump(const Duration(milliseconds: 250));
      expect(controller.rect, rect);
      expect(controller.opacity, lessThan(.02));
      await mouse.removePointer();
      final clover = find.byTooltip('Clover');
      await tester.ensureVisible(clover);
      await tester.pump();
      await tester.tap(clover);
      await tester.pump();
      expect(
        tester
            .widgetList<AetherExpressiveShape>(
              find.byType(AetherExpressiveShape),
            )
            .first
            .shape,
        AetherShapeType.clover,
      );
      final hit = find.descendant(
        of: find.byType(Primitives),
        matching: find.byType(AetherTouchHitArea),
      );
      await tester.ensureVisible(hit);
      await tester.pump();
      await tester.tapAt(tester.getCenter(hit) + const Offset(19, 0));
      await tester.pump();
      expect(find.text('Hits  1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  }
  for (final width in [360, 840, 1280]) {
    testWidgets('theme and spring controls at $width dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 800);
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() {
        tester.view.reset();
        debugDefaultTargetPlatformOverride = null;
      });
      if (capture) await tester.runAsync(loadGalleryFonts);
      const key = ValueKey('gallery');
      await tester.pumpWidget(
        const RepaintBoundary(key: key, child: Gallery()),
      );
      await jump(tester, 'Theme & Motion');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (capture) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('build/gallery-$width.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      expect(find.text('Nested scope'), findsOneWidget);
      await tester.tap(find.byTooltip('Light mode'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Dark mode'), findsOneWidget);
      await tester.enterText(find.byType(AetherTextField), '#AC5100');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        AetherTheme.of(tester.element(find.text('Theme'))).seedColor,
        const Color(0xffac5100),
      );
      await tester.tap(find.byTooltip('#7C3AED'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Touch'));
      await tester.pumpAndSettle();
      expect(find.text('44 dp'), findsOneWidget);
      expect(find.text('28 dp'), findsOneWidget);
      await tester.tap(find.text('Tonal spot').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vibrant').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('contrast')));
      await tester.pumpAndSettle();
      final theme = AetherTheme.of(tester.element(find.text('Theme')));
      expect(theme.contrastLevel, .5);
      expect(theme.variant, DynamicSchemeVariant.vibrant);
      expect(theme.seedColor, const Color(0xff7c3aed));
      final demo = find.text('Interrupt at 90 ms');
      await tester.ensureVisible(demo);
      await tester.pumpAndSettle();
      await tester.tap(demo);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.ensureVisible(find.text('Reverse target'));
      await tester.pump();
      await tester.tap(find.text('Reverse target'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('reduce-motion')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reduce-motion')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AetherButton>(
              find.widgetWithText(AetherButton, 'Interrupt at 90 ms'),
            )
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
