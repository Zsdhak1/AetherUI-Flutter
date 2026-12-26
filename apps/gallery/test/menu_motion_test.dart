import 'dart:io';
import 'dart:ui' as ui;

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_window/aether_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallery/main.dart';
import 'package:material_ui/material_ui.dart';

import 'gallery_test.dart' show capture, loadGalleryFonts;

void main() {
  for (final width in [1280, 390]) {
    testWidgets(
      'Menu motion at $width: fixed origin, choice, interruption and keyboard',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width.toDouble(), width == 390 ? 844 : 720);
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        addTearDown(() {
          t.view.reset();
          debugDefaultTargetPlatformOverride = null;
        });
        if (capture) await t.runAsync(loadGalleryFonts);
        final oldShadows = debugDisableShadows;
        debugDisableShadows = false;
        addTearDown(() => debugDisableShadows = oldShadows);
        const key = ValueKey('menu-window');
        await t.pumpWidget(
          RepaintBoundary(
            key: key,
            child: Gallery(
              studyMenu: true,
              window: width == 390 ? null : AetherWindowController(),
            ),
          ),
        );
        await t.pumpAndSettle();
        Future<void> shot(String name) async {
          if (!capture) return;
          final boundary = t.renderObject<RenderRepaintBoundary>(
            find.byKey(key),
          );
          await t.runAsync(() async {
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final path = name.startsWith('frame')
                ? 'build/menu-frames/$name.png'
                : '../../docs/menu_${width}_$name.png';
            await File(path).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        final b = find.byKey(const ValueKey('connected')),
            a = find.byKey(const ValueKey('classic'));
        final point = t.getCenter(b);
        final title = find.descendant(
          of: b,
          matching: find.text('Last edited'),
        );
        final origin = t.getTopLeft(title);
        final heading = find.descendant(
          of: find.byKey(const ValueKey('expanded-heading')),
          matching: find.text('Last edited'),
        );
        await shot('closed');
        if (capture &&
            width == 1280 &&
            const bool.fromEnvironment('MENU_FRAMES')) {
          await t.runAsync(
            () => Directory('build/menu-frames').create(recursive: true),
          );
          final mouse = await t.createGesture(kind: ui.PointerDeviceKind.mouse);
          await mouse.addPointer(location: const Offset(1, 1));
          for (int frame = 0; frame < 126; frame++) {
            if (frame == 10 || frame == 74) await t.tapAt(point);
            if (frame == 29 || frame == 93) {
              await mouse.moveTo(t.getCenter(find.text('File size').last));
            }
            if (frame == 41 || frame == 104) {
              await mouse.moveTo(
                t.getCenter(
                  find.text(frame == 41 ? 'Name' : 'Last edited').first,
                ),
              );
            }
            if (frame == 51 || frame == 111) {
              await t.tapAt(
                t.getCenter(
                  find.text(frame == 51 ? 'Name' : 'Last edited').first,
                ),
              );
            }
            if (frame == 52 || frame == 112) {
              await mouse.moveTo(const Offset(1, 1));
            }
            await t.pump(const Duration(milliseconds: 40));
            await shot('frame${frame.toString().padLeft(3, '0')}');
          }
          await mouse.removePointer();
          await t.pumpAndSettle();
        }
        await t.tapAt(point);
        await t.pump();
        await t.pump(const Duration(milliseconds: 75));
        await shot('opening');
        expect(t.getTopLeft(heading).dy, closeTo(origin.dy, .1));
        await t.pumpAndSettle();
        await shot('open');
        expect(t.getTopLeft(heading), origin);
        await t.tap(find.text('Name'));
        await t.pumpAndSettle();
        expect(t.widget<AetherExpandingMenu>(b).label, 'Name');
        expect(t.widget<AetherExpandingMenu>(a).label, 'Name');
        await t.tapAt(point);
        await t.pump();
        await t.pump(const Duration(milliseconds: 65));
        await t.tapAt(point);
        await t.pump(const Duration(milliseconds: 25));
        await t.tapAt(point);
        await t.pumpAndSettle();
        expect(find.text('File size'), findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(find.text('File size'), findsNothing);
        await t.tap(find.byKey(const ValueKey('menu-slow')));
        await t.pumpAndSettle();
        await t.tap(find.text('Bottom toolbar'));
        await t.pumpAndSettle();
        await t.tap(b);
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
        await t.pumpAndSettle();
        await shot('bottom');
        if (width == 1280) {
          expect(
            t.getCenter(find.text('File size')).dy,
            lessThan(t.getCenter(b).dy),
          );
          await t.tap(a);
          await t.pumpAndSettle();
          expect(find.byType(AetherMorphingPopup), findsOneWidget);
        }
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        await t.tap(b);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(t.widget<AetherExpandingMenu>(b).label, 'Last edited');
        expect(t.takeException(), isNull);
      },
    );
  }
}
