import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/main.dart';
import 'package:aether_studio/src/bridge.dart';
import 'package:aether_studio/src/example.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final fallback in [false, true]) {
    testWidgets(
      'Real MCP client and CLI use isolated Studio session, then accept and undo · fallback=$fallback',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(1366, 768);
        addTearDown(t.view.reset);
        final root = Directory.systemTemp.createTempSync('aether-mcp-fixture');
        final local = Directory('${root.path}/local');
        final roaming = Directory('${root.path}/roaming');
        final temp = Directory('${root.path}/temp')..createSync();
        final env = {
          'LOCALAPPDATA': local.path,
          'APPDATA': roaming.path,
          'TEMP': temp.path,
          'TMP': temp.path,
          'FIXTURE_DIR': root.path,
        };
        final roots = studioRoots(environment: env, temp: temp.path);
        if (fallback) File(roots.first.path).createSync(recursive: true);
        final home = chooseHome(roots);
        expect(home.path, roots[fallback ? 1 : 0].path);
        env['FIXTURE_HOME'] = home.path;
        final e = Editor(example())..restrictAI = true;
        e.select([e.page.layers.last.id]);
        final original = e.current.doc.encode();
        await t.pumpWidget(StudioApp(initial: e, home: home));
        await t.pumpAndSettle();
        final node = find
            .ancestor(
              of: find.byType(DesignSurface),
              matching: find.byType(RepaintBoundary),
            )
            .first;
        final boundary = t.renderObject<RenderRepaintBoundary>(node);
        await t.runAsync(() async {
          final server = StudioBridge(
            e,
            () async {
              final img = await boundary.toImage(pixelRatio: .5);
              final bytes = await img.toByteData(
                format: ui.ImageByteFormat.png,
              );
              img.dispose();
              return bytes!.buffer.asUint8List();
            },
            home: roots.first,
            fallback: roots.skip(1).toList(),
          );
          await server.start();
          try {
            final r = await Process.run(
              'node',
              ['../../tools/aether_mcp/test.mjs'],
              environment: env,
              stdoutEncoding: utf8,
              stderrEncoding: utf8,
            );
            expect(r.exitCode, 0, reason: '${r.stderr}');
            expect(r.stdout, contains('review OK'));
          } finally {
            await server.stop();
          }
          expect(server.descriptor.existsSync(), false);
        });
        await t.pumpAndSettle();
        expect(e.current.doc.encode(), original);
        expect(e.pending!.selected.single.s('text'), '设备参数');
        await t.tap(find.text('接受'));
        await t.pumpAndSettle();
        expect(e.current.selected.single.s('text'), '设备参数');
        final draft = File('${home.path}/draft.aether');
        expect(
          Design.parse(jsonDecode(draft.readAsStringSync()))
              .pages
              .first
              .layers
              .last
              .s('text'),
          '设备参数',
        );
        e.undo();
        await t.pumpAndSettle();
        expect(e.current.doc.encode(), original);
        e.select(e.page.layers.take(2).map((l) => l.id));
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final server = StudioBridge(
            e,
            () async => throw StateError('no image requested'),
            home: home,
          );
          await server.start();
          try {
            e.reviewAI = false;
            final r = await Process.run(
              'node',
              ['../../tools/aether_mcp/test.mjs'],
              environment: {...env, 'STUDIO_FLOW_TEST': '1'},
              stdoutEncoding: utf8,
              stderrEncoding: utf8,
            );
            expect(r.exitCode, 0, reason: '${r.stderr}');
            expect(r.stdout, contains('flow review OK'));
          } finally {
            await server.stop();
          }
        });
        await t.pumpAndSettle();
        expect(e.pending!.page.flows.values.single.gap, 24);
        expect(e.current.doc.encode(), original);
        await t.tap(find.text('变更清单'));
        await t.pumpAndSettle();
        expect(find.textContaining('间距 24'), findsWidgets);
        await t.tap(find.text('完成'));
        await t.pumpAndSettle();
        await t.tap(find.text('放弃'));
        await t.pumpAndSettle();
        expect(e.pending, isNull);
        expect(e.current.doc.encode(), original);
        draft.deleteSync();
        home.deleteSync();
        if (fallback) File(roots.first.path).deleteSync();
        for (final dir in [local, roaming, temp]) {
          if (dir.existsSync() && dir.listSync().isEmpty) dir.deleteSync();
        }
        if (root.listSync().isEmpty) root.deleteSync();
      },
      timeout: const Timeout(Duration(seconds: 70)),
    );
  }
  test('Fallback preserves the newest draft when the primary directory becomes accessible', () {
    final root = Directory.systemTemp.createTempSync('studio-recovery');
    final a = Directory('${root.path}/a');
    final b = Directory('${root.path}/b');
    final draft = File('${b.path}/draft.aether');
    atomicWrite(draft, [1, 2, 3]);
    expect(chooseHome([a, b]), same(b));
    expect(draft.readAsBytesSync(), [1, 2, 3]);
    expect(b.listSync().length, 1);
    draft.deleteSync();
    b.deleteSync();
    root.deleteSync();
  });
  test(
    'Graceful failure when every session directory is blocked; retry works',
    () async {
      final root = Directory.systemTemp.createTempSync('studio-blocked');
      final blocked = File('${root.path}/not-a-dir')..createSync();
      final dir = Directory(blocked.path);
      final server = StudioBridge(
        Editor(example()),
        () async => throw StateError('no screenshot requested'),
        home: dir,
      );
      await expectLater(server.start(), throwsA(isA<FileSystemException>()));
      expect(server.active, isFalse);
      blocked.deleteSync();
      await server.start();
      expect(server.descriptor.existsSync(), isTrue);
      await server.stop();
      dir.deleteSync();
      root.deleteSync();
    },
  );
}
