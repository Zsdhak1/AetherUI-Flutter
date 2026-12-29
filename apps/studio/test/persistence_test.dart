import 'dart:convert';
import 'dart:io';

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/main.dart';
import 'package:aether_studio/src/storage.dart';
import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Design _buildLargeDesign(int targetAssetBytes, {String pageName = '大文档'}) {
  final doc = Design(pages: [Sheet(pageName)]);
  const chunkSize = 512 * 1024;
  var remaining = targetAssetBytes;
  var idx = 0;
  while (remaining > 0) {
    final len = remaining > chunkSize ? chunkSize : remaining;
    doc.pages.first.layers.add(
      Layer(
        'image',
        props: {
          'x': (idx % 10) * 40,
          'y': (idx ~/ 10) * 40,
          'w': 120,
          'h': 90,
          'name': 'img_$idx',
          'asset': 'A' * len,
        },
      ),
    );
    remaining -= len;
    idx++;
  }
  doc.check();
  return doc;
}

void main() {
  test('Worker coalesces rapid draft writes by sequence number and leaves no .tmp files', () async {
    final dir = Directory.systemTemp.createTempSync('studio-coalesce-');
    final worker = StudioPersistenceWorker();
    try {
      final draft = File('${dir.path}/draft.aether');
      final futures = <Future<bool>>[];
      for (var seq = 1; seq <= 20; seq++) {
        final doc = Design(
          pages: [
            Sheet(
              'Page $seq',
              layers: [
                Layer('text', props: {'text': 'rev-$seq', 'x': seq * 5}),
              ],
            ),
          ],
        );
        futures.add(worker.writeDraft(draft, doc.toJson(), seq: seq));
      }
      final results = await Future.wait(futures);
      final actualDiskWrites = results.where((w) => w).length;
      expect(actualDiskWrites, lessThanOrEqualTo(2));
      expect(actualDiskWrites, greaterThanOrEqualTo(1));
      expect(results.last, isTrue);

      final parsed = Design.parse(jsonDecode(draft.readAsStringSync()));
      expect(parsed.pages.first.name, 'Page 20');
      expect(parsed.pages.first.layers.single.s('text'), 'rev-20');

      final leftoverTmp = dir
          .listSync()
          .where((e) => e.path.endsWith('.tmp'))
          .toList();
      expect(leftoverTmp, isEmpty);
    } finally {
      await worker.close();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
  });

  test('Worker executes explicit pre-AI snapshot strictly before draft write in FIFO order', () async {
    final dir = Directory.systemTemp.createTempSync('studio-ai-order-');
    final worker = StudioPersistenceWorker();
    try {
      final draft = File('${dir.path}/draft.aether');
      final snapshot = File('${dir.path}/snapshots/2026-01-01-AI前.aether');

      final preAi = Design(
        pages: [
          Sheet(
            'PreAI',
            layers: [
              Layer('text', props: {'text': 'before-ai'}),
            ],
          ),
        ],
      );
      final postAi = Design(
        pages: [
          Sheet(
            'PostAI',
            layers: [
              Layer('text', props: {'text': 'after-ai'}),
            ],
          ),
        ],
      );

      final order = <String>[];
      final fSnap = worker
          .writeSnapshot(snapshot, preAi.toJson())
          .then((_) => order.add('snapshot'));
      final fDraft = worker
          .writeDraft(draft, postAi.toJson(), seq: 1)
          .then((_) => order.add('draft'));
      await Future.wait([fSnap, fDraft]);

      expect(order, ['snapshot', 'draft']);
      expect(
        Design.parse(jsonDecode(snapshot.readAsStringSync()))
            .pages
            .first
            .layers
            .single
            .s('text'),
        'before-ai',
      );
      expect(
        Design.parse(jsonDecode(draft.readAsStringSync()))
            .pages
            .first
            .layers
            .single
            .s('text'),
        'after-ai',
      );
    } finally {
      await worker.close();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
  });

  test('Worker readDesign loads 10 MB payload off UI isolate and enforces 40 MB limit', () async {
    final dir = Directory.systemTemp.createTempSync('studio-read-');
    final worker = StudioPersistenceWorker();
    try {
      // Missing file with allowMissing: true returns null.
      final missing = File('${dir.path}/missing.aether');
      expect(await worker.readDesign(missing, allowMissing: true), isNull);

      // 10 MB design roundtrip.
      final bigDoc = _buildLargeDesign(10 * 1024 * 1024, pageName: '十兆页面');
      final bigFile = File('${dir.path}/big.aether');
      await worker.writeJson(bigFile, bigDoc.toJson());
      expect(bigFile.lengthSync(), greaterThan(10 * 1024 * 1024));

      final loaded = await worker.readDesign(bigFile);
      expect(loaded, isNotNull);
      expect(loaded!.pages.first.name, '十兆页面');
      expect(
        loaded.pages.first.layers.length,
        bigDoc.pages.first.layers.length,
      );

      // Over 40 MB cap must throw FormatException('文件超过 40 MB').
      final oversized = File('${dir.path}/oversized.aether');
      final raf = oversized.openSync(mode: FileMode.write);
      try {
        raf.setPositionSync(StudioPersistenceWorker.maxDesignBytes + 1);
        raf.writeByteSync(0x20);
      } finally {
        raf.closeSync();
      }
      await expectLater(
        worker.readDesign(oversized),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            '文件超过 40 MB',
          ),
        ),
      );
    } finally {
      await worker.close();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
  });

  test(
    'Worker listSnapshots returns .aether files sorted descending',
    () async {
      final dir = Directory.systemTemp.createTempSync('studio-snaps-');
      final worker = StudioPersistenceWorker();
      try {
        final snapsDir = Directory('${dir.path}/snapshots');
        expect(await worker.listSnapshots(snapsDir), isEmpty);

        snapsDir.createSync(recursive: true);
        File('${snapsDir.path}/2026-01-01-手动.aether').writeAsStringSync('{}');
        File('${snapsDir.path}/2026-01-03-AI前.aether').writeAsStringSync('{}');
        File('${snapsDir.path}/2026-01-02-手动.aether').writeAsStringSync('{}');
        File('${snapsDir.path}/ignore.txt').writeAsStringSync('x');

        final listed = await worker.listSnapshots(snapsDir);
        expect(listed.map((f) => f.uri.pathSegments.last).toList(), [
          '2026-01-03-AI前.aether',
          '2026-01-02-手动.aether',
          '2026-01-01-手动.aether',
        ]);
      } finally {
        await worker.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      }
    },
  );

  testWidgets(
    'Disposing Studio with an unflushed debounced edit flushes draft atomically, releases draftLock, and closes worker',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 720);
      addTearDown(t.view.reset);

      final home = Directory.systemTemp.createTempSync('studio-dispose-flush-');
      addTearDown(() {
        if (home.existsSync()) home.deleteSync(recursive: true);
      });

      final worker = StudioPersistenceWorker();
      final seed = Design(
        pages: [
          Sheet(
            'FlushPage',
            layers: [
              Layer('text', props: {'text': 'initial', 'x': 100, 'y': 100}),
            ],
          ),
        ],
      );
      final draft = File('${home.path}/draft.aether');
      atomicWrite(draft, utf8.encode(seed.encode()));

      await t.pumpWidget(
        StudioApp(
          home: home,
          persistence: worker,
          draftDebounce: const Duration(milliseconds: 500),
        ),
      );
      await t.runAsync(worker.flush);
      await t.pump();

      // Trigger an edit via keyboard (Ctrl+A then arrowRight) and immediately
      // unmount before the 500 ms debounce timer expires.
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyA);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pump();

      // Unmount triggers dispose() while the 500 ms debounce timer is still pending.
      await t.pumpWidget(const SizedBox.shrink());
      await t.runAsync(worker.close);

      expect(worker.isClosed, isTrue);
      final persisted = Design.parse(jsonDecode(draft.readAsStringSync()));
      expect(persisted.pages.first.layers.single.rect.left, 101);

      final tmpFiles = home
          .listSync()
          .where((e) => e.path.endsWith('.tmp'))
          .toList();
      expect(tmpFiles, isEmpty);

      // Verify draftLock was released by acquiring an exclusive lock.
      final lockFile = File('${home.path}/draft.lock');
      final probe = lockFile.openSync(mode: FileMode.append);
      try {
        probe.lockSync(FileLock.exclusive);
        probe.unlockSync();
      } finally {
        probe.closeSync();
      }
    },
  );

  testWidgets(
    'Corrupt startup draft creates .bak backup and displays recovery notice',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 720);
      addTearDown(t.view.reset);

      final home = Directory.systemTemp.createTempSync('studio-corrupt-');
      addTearDown(() {
        if (home.existsSync()) home.deleteSync(recursive: true);
      });

      final draft = File('${home.path}/draft.aether');
      draft.writeAsStringSync('{not valid json!!!');

      final worker = StudioPersistenceWorker();
      await t.pumpWidget(StudioApp(home: home, persistence: worker));
      await t.runAsync(worker.flush);
      await t.pump();
      // Flush the backup copyFile queued in the catch block, then render the
      // setState(() => notice = nextNotice) frame.
      await t.runAsync(worker.flush);
      await t.pump();
      await t.pump();

      final backups = home
          .listSync()
          .where((e) => e.path.endsWith('.bak'))
          .toList();
      expect(backups, hasLength(1));
      expect(find.textContaining('草稿损坏，已保留备份'), findsOneWidget);

      await t.pumpWidget(const SizedBox.shrink());
      await t.runAsync(worker.close);
    },
  );

  testWidgets(
    'Version history dialog loads snapshots asynchronously once, saves manual snapshot, and restores snapshot',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);

      final home = Directory.systemTemp.createTempSync('studio-history-');
      addTearDown(() {
        if (home.existsSync()) home.deleteSync(recursive: true);
      });

      final snapDir = Directory('${home.path}/snapshots')
        ..createSync(recursive: true);
      final snapDoc = Design(pages: [Sheet('历史快照页')]);
      atomicWrite(
        File('${snapDir.path}/2026-01-01T00-00-00.000-手动.aether'),
        utf8.encode(snapDoc.encode()),
      );

      final editor = Editor(Design(pages: [Sheet('当前页')]));
      final worker = StudioPersistenceWorker();
      await t.pumpWidget(
        StudioApp(initial: editor, home: home, persistence: worker),
      );
      await t.runAsync(worker.flush);
      await t.pump();

      final historyButton = find.byWidgetPredicate(
        (w) => w is AetherIconButton && w.tooltip == '版本历史',
      );
      // Open 版本历史 dialog.
      await t.tap(historyButton);
      await t.pump();
      await t.runAsync(worker.flush);
      await t.pump();
      await t.pump();

      expect(find.text('本地快照 · 最近 10 项'), findsOneWidget);
      expect(find.text('2026-01-01T00-00-00.000-手动.aether'), findsOneWidget);

      // Save a manual snapshot off the UI isolate.
      await t.tap(find.text('保存当前快照'));
      await t.pump();
      await t.runAsync(worker.flush);
      await t.pump();
      await t.pump();
      expect(snapDir.listSync().whereType<File>().length, 2);

      // Reopen dialog and restore the initial saved snapshot asynchronously.
      await t.tap(historyButton);
      await t.pump();
      await t.runAsync(worker.flush);
      await t.pump();
      await t.pump();
      final snapTile = find.ancestor(
        of: find.text('2026-01-01T00-00-00.000-手动.aether'),
        matching: find.byType(ListTile),
      );
      await t.tap(find.descendant(of: snapTile, matching: find.text('恢复')));
      await t.pump();
      await t.runAsync(worker.flush);
      await t.pump();
      await t.pump();

      expect(editor.page.name, '历史快照页');

      await t.pumpWidget(const SizedBox.shrink());
      await t.runAsync(worker.close);
    },
  );
}
