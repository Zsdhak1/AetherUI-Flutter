import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_ui/aether_ui.dart';
import 'package:aether_window/aether_window.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'src/bridge.dart';
import 'src/canvas.dart';
import 'src/clipboard.dart';
import 'src/example.dart';
import 'src/export.dart';
import 'src/templates.dart';

part 'src/arrangement.dart';
part 'src/panels.dart';
part 'src/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final window = AetherWindowController();
  // Keep the native title bar outside of F5 preview.
  runApp(StudioApp(window: window));
}

class StudioApp extends StatefulWidget {
  const StudioApp({
    super.key,
    this.window,
    this.initial,
    this.home,
    this.persistence,
    this.draftDebounce = const Duration(milliseconds: 350),
  });
  final AetherWindowController? window;
  final Editor? initial;
  final Directory? home;
  final StudioPersistenceWorker? persistence;
  final Duration draftDebounce;
  @override
  State<StudioApp> createState() => _AppState();
}

class _AppState extends State<StudioApp> {
  bool light = false;
  late final roots = widget.home == null ? studioRoots() : [widget.home!];
  late final home = chooseHome(roots);
  @override
  Widget build(BuildContext context) {
    final theme = AetherThemeData(
      seedColor: const Color(0xff5467e9),
      density: AetherDensity.compact,
      brightness: light ? Brightness.light : Brightness.dark,
    );
    return MaterialApp(
      title: 'Aether Studio',
      debugShowCheckedModeBanner: false,
      theme: theme.toThemeData(),
      themeAnimationDuration: Duration.zero,
      builder: (ctx, child) => AetherTheme(data: theme, child: child!),
      home: AetherOverlayHost(
        child: Studio(
          window: widget.window,
          initial: widget.initial,
          home: home,
          roots: roots,
          persistence: widget.persistence,
          draftDebounce: widget.draftDebounce,
          toggle: () => setState(() => light = !light),
        ),
      ),
    );
  }
}

class Studio extends StatefulWidget {
  const Studio({
    super.key,
    required this.home,
    required this.roots,
    required this.toggle,
    this.window,
    this.initial,
    this.persistence,
    this.draftDebounce = const Duration(milliseconds: 350),
  });
  final Directory home;
  final List<Directory> roots;
  final AetherWindowController? window;
  final Editor? initial;
  final StudioPersistenceWorker? persistence;
  final Duration draftDebounce;
  final VoidCallback toggle;
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> {
  late final Editor e;
  late final StudioBridge bridge;
  final art = GlobalKey<ArtboardState>();
  final palette = AetherOverlayController();
  final captureKey = GlobalKey();
  final zoom = ValueNotifier<double>(1);
  final liveBounds = ValueNotifier<Rect?>(null);
  final paneScroll = ScrollController();
  final tabs = ScrollController();
  static const pageTabWidth = 164.0;
  final pageCameras = <String, ({double? scale, Offset pan})>{};
  final pageSelections = <String, Set<String>>{};
  String? pageDragToken;
  (String, int)? revealedPage;

  void navigatePage(String id) => guard(() {
    if (id == e.current.pageId || reviewing || e.busy) return;
    final next = e.current.doc.pages.where((p) => p.id == id).firstOrNull;
    if (next == null) return;
    pageSelections[e.current.pageId] = {...e.current.selection};
    final valid = next.layers.map((l) => l.id).toSet();
    e.switchPage(
      id,
      selection: (pageSelections[id] ?? {}).where(valid.contains),
    );
  });

  void cyclePage(int delta) {
    final pages = e.current.doc.pages;
    final index = pages.indexWhere((p) => p.id == e.current.pageId);
    final next = index + delta;
    if (next >= 0 && next < pages.length) navigatePage(pages[next].id);
  }

  void revealPageTab() {
    final index = e.visible.doc.pages.indexWhere((p) => p.id == e.page.id);
    final target = (e.page.id, index);
    if (index < 0 || revealedPage == target) return;
    revealedPage = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !tabs.hasClients || revealedPage != target) return;
      final position = tabs.position;
      if (!position.hasContentDimensions) return;
      final start = index * pageTabWidth;
      final end = start + pageTabWidth;
      final offset = start < position.pixels
          ? start
          : end > position.pixels + position.viewportDimension
          ? end - position.viewportDimension
          : position.pixels;
      tabs.jumpTo(offset.clamp(0.0, position.maxScrollExtent));
    });
  }

  final notices = GlobalKey<ScaffoldMessengerState>();
  late final File draft;
  late final StudioPersistenceWorker persistence;
  RandomAccessFile? draftLock;
  AppLifecycleListener? _lifecycle;
  Timer? _draftTimer;
  Design? _pendingDraftDoc;
  int _draftSeq = 0;
  bool _persistenceClosed = false;

  Directory get snapshots => Directory('${widget.home.path}/snapshots');
  Future<List<File>> listSavedFrames() =>
      persistence.listSnapshots(snapshots, recoveryHome: widget.home);

  // When every probe fails, chooseHome still returns a path for the UI.
  // A safe snapshots leaf alone cannot establish that its parent is trusted.
  void checkRecoveryHome() {
    if (!isOwnedStudioDirectory(widget.home)) {
      throw FileSystemException('恢复目录不可用', widget.home.path);
    }
  }

  Future<void> snapshotAsync(Design doc, String reason) {
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final file = File('${snapshots.path}/$stamp-$reason-${uid()}.aether');
    return persistence.writeSnapshot(
      file,
      doc.toJson(),
      recoveryHome: widget.home,
      private: true,
    );
  }

  Future<void> recoverSnapshot(File file) => asyncTask(() async {
    final doc = await readDesignAsync(file);
    if (!mounted) return;
    e.busy = false;
    e.restore(Frame(doc, doc.pages.first.id, {}, label: '本地快照'));
    tell('快照已恢复到画布，可撤销');
  });

  File chooseDraft() {
    final dir = widget.home;
    if (widget.initial == null) {
      try {
        checkRecoveryHome();
        final lock = File('${dir.path}/draft.lock');
        if (FileSystemEntity.isLinkSync(lock.path) ||
            FileSystemEntity.isLinkSync('${dir.path}/draft.aether')) {
          throw FileSystemException('恢复文件为符号链接', dir.path);
        }
        final handle = lock.openSync(mode: FileMode.append);
        try {
          handle.lockSync(FileLock.exclusive);
          draftLock = handle;
        } on FileSystemException {
          handle.closeSync();
          notice = '另一实例正在编辑。本窗口草稿保存至 snapshots';
          return isolatedDraft();
        }
      } on FileSystemException {
        notice = '无法锁定恢复文件，使用独立草稿，请及时另存为';
        return isolatedDraft();
      }
    }
    return File('${dir.path}/draft.aether');
  }

  File isolatedDraft() => File(
    '${snapshots.path}/${DateTime.now().toIso8601String().replaceAll(':', '-')}-$pid-${uid()}.aether',
  );

  Design? recorded, saved;
  String? path;
  DesignFileRevision? savedFileRevision;
  String unnamed = '示例 · 工作站';
  bool snap = true,
      grid = false,
      hand = false,
      preview = false,
      responsive = false;
  bool left = true, right = true, loading = false;
  int tab = 0;
  String filter = '', notice = '';
  StudioFragment? clipboard;
  String? clipboardSerial, pastePageId;
  Future<void> clipboardWrite = Future.value();
  int clipboardGeneration = 0;
  bool clipboardWriteFailed = false, readingClipboard = false;
  int pasteCount = 0;
  String? repeatToken;
  Offset repeatOffset = const Offset(16, 16);
  String alignmentRef = 'selection';
  String? keyLayer;
  String? flowMember;
  String get referenceId {
    if (e.visible.selection.contains(keyLayer)) return keyLayer!;
    return e.visible.selection.firstOrNull ?? '';
  }

  double horizontalGap = 16, verticalGap = 16;
  int columns = 2;
  int get unitCount => layoutUnits(e.selected).length;
  int get columnCount => columns.clamp(1, math.max(1, unitCount));
  void align(String mode, [Json extra = const {}]) {
    final ref =
        alignmentRef == 'key' &&
            !{
              'left',
              'right',
              'top',
              'bottom',
              'centerX',
              'centerY',
              'center',
              'sameSize',
              'sameHeight',
              'sameWidth',
            }.contains(mode)
        ? 'selection'
        : alignmentRef;
    run('align', {
      'mode': mode,
      'reference': ref,
      if (referenceId.isNotEmpty) 'keyId': referenceId,
      'gapX': horizontalGap,
      'gapY': verticalGap,
      'columns': columnCount,
      if (mode == 'gapX' || mode == 'gapY')
        'gap': mode == 'gapX' ? horizontalGap : verticalGap,
      ...extra,
    }, alignments[mode]?.$2 ?? layoutNames[mode] ?? '排列');
  }

  void duplicate() {
    final delta = e.token == repeatToken ? repeatOffset : const Offset(16, 16);
    run('duplicate', {'dx': delta.dx, 'dy': delta.dy});
  }

  void moveFlowChild(String member, int delta) {
    if (reviewing ||
        e.busy ||
        e.current.selection.length != 1 ||
        !e.current.selection.contains(member)) {
      return;
    }
    final layer = e.selected.single;
    final flow = e.page.flows[layer.group];
    if (flow == null || !canReorderFlow(e.page, flow)) return;
    final previous = flow.members.indexOf(member);
    final next = previous + delta;
    if (next < 0 || next >= flow.members.length) return;
    final order = [...flow.members]..removeAt(previous);
    order.insert(next, member);
    run('flow', {
      'action': 'set',
      'ids': flow.members,
      'members': order,
    }, '自动布局排序');
  }

  void cycleSelection(bool backwards) {
    final ids = layoutUnits(e.page.layers.where((l) => !l.hidden && !l.locked))
        .map((u) => u.members.first.id)
        .toList();
    if (ids.isEmpty) return;
    final i = ids.indexWhere(e.current.selection.contains);
    e.select([
      ids[(i < 0
              ? (backwards ? ids.length - 1 : 0)
              : i + (backwards ? -1 : 1)) %
          ids.length],
    ]);
  }

  Json? brush;
  final search = TextEditingController();
  final layerFilter = TextEditingController();
  String? layerDragToken;
  final collapsedLayerGroups = <(String, String)>{};
  (String, String)? layerRangeAnchor;
  bool get typing {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx?.widget is EditableText ||
        ctx?.findAncestorWidgetOfExactType<EditableText>() != null ||
        ctx?.findAncestorWidgetOfExactType<AetherTextField>() != null;
  }

  AetherColorPalette get c => AetherTheme.colorsOf(context);
  bool get reviewing => e.pending != null;
  bool get dirty => !identical(saved, e.current.doc);
  String get title => path?.split(Platform.pathSeparator).last ?? unnamed;
  @override
  void initState() {
    super.initState();
    persistence = widget.persistence ?? StudioPersistenceWorker();
    persistence.start();
    draft = chooseDraft();
    if (widget.home.path != widget.roots.first.path) {
      notice = '正在使用备用目录，请另存设计';
    }
    e = widget.initial ?? Editor(example());
    recorded = e.current.doc;
    saved = recorded;
    bridge = StudioBridge(
      e,
      () => capture(previewSize: true),
      capturePage: (pageId) => capture(previewSize: true, pageId: pageId),
      home: widget.home,
      fallback: widget.roots,
      editing: () =>
          typing ||
          palette.isOpen ||
          ModalRoute.of(context)?.isCurrent == false,
    );
    e.addListener(changed);
    HardwareKeyboard.instance.addHandler(keys);
    _lifecycle = AppLifecycleListener(
      onExitRequested: () async {
        await flushPersistence(close: true);
        return ui.AppExitResponse.exit;
      },
    );
    if (draftLock != null) {
      unawaited(_recoverStartupDraft(recorded!));
    }
  }

  Future<void> _recoverStartupDraft(Design initialDoc) async {
    try {
      final recovered = await persistence.readDesign(draft, allowMissing: true);
      if (recovered == null || !mounted || _persistenceClosed) return;
      if (!identical(e.current.doc, initialDoc) || e.past.isNotEmpty) return;
      recorded = recovered;
      saved = null;
      unnamed = '恢复的设计';
      notice = '已恢复上次的画布 · 请另存为设计文件';
      e.replace(recovered);
      art.currentState?.reset();
    } catch (_) {
      if (!mounted || _persistenceClosed) return;
      var nextNotice = '草稿损坏，已保留备份';
      try {
        await persistence.copyFile(draft, '${draft.path}.${uid()}.bak');
      } on FileSystemException {
        nextNotice = '恢复草稿不可读，请另存为新文件';
      }
      if (mounted) setState(() => notice = nextNotice);
    }
  }

  Future<Design> readDesignAsync(File f) async {
    final doc = await persistence.readDesign(f);
    if (doc == null) invalid('无法读取设计文件');
    return doc;
  }

  Future<void> _writeDraftAsync(Design doc) async {
    if (_persistenceClosed || persistence.isClosed) return;
    final seq = ++_draftSeq;
    try {
      await persistence.writeDraft(
        draft,
        doc.toJson(),
        seq: seq,
        recoveryHome: draft.parent.path != widget.home.path
            ? widget.home
            : null,
        private: true,
      );
      if (mounted && seq == _draftSeq) {
        setState(() {
          notice = draft.parent.path != widget.home.path
              ? '独立草稿已保存，请另存设计'
              : widget.home.path == widget.roots.first.path
              ? '草稿已保存'
              : '备用草稿已保存，请另存设计';
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() => notice = '草稿保存失败：$err');
      }
    }
  }

  void _flushDebouncedDraft() {
    _draftTimer?.cancel();
    _draftTimer = null;
    final pending = _pendingDraftDoc;
    _pendingDraftDoc = null;
    if (pending != null && !_persistenceClosed && !persistence.isClosed) {
      unawaited(_writeDraftAsync(pending));
    }
  }

  Future<void> flushPersistence({bool close = false}) async {
    _draftTimer?.cancel();
    _draftTimer = null;
    final pending = _pendingDraftDoc;
    _pendingDraftDoc = null;
    if (pending != null && !persistence.isClosed && draft.parent.existsSync()) {
      final seq = ++_draftSeq;
      try {
        await persistence.writeDraft(
          draft,
          pending.toJson(),
          seq: seq,
          recoveryHome: draft.parent.path != widget.home.path
              ? widget.home
              : null,
          private: true,
        );
      } catch (_) {
        // Best-effort flush on exit/close.
      }
    }
    if (close) {
      _persistenceClosed = true;
      await persistence.close();
      draftLock?.closeSync();
      draftLock = null;
    } else if (!persistence.isClosed) {
      await persistence.flush();
    }
  }

  void changed() {
    if (reviewing && palette.isOpen) palette.close();
    revealPageTab();
    if (recorded != e.current.doc) {
      final doc = e.current.doc;
      final previous = recorded;
      recorded = doc;
      if (e.current.ai) {
        _draftTimer?.cancel();
        _draftTimer = null;
        _pendingDraftDoc = null;
        if (widget.initial == null && previous != null) {
          unawaited(
            snapshotAsync(previous, 'AI前').catchError((Object err) {
              if (mounted) setState(() => notice = '草稿保存失败：$err');
            }),
          );
        }
        unawaited(_writeDraftAsync(doc));
      } else {
        _pendingDraftDoc = doc;
        _draftTimer?.cancel();
        _draftTimer = Timer(widget.draftDebounce, _flushDebouncedDraft);
      }
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(keys);
    e.removeListener(changed);
    _lifecycle?.dispose();
    _lifecycle = null;
    _draftTimer?.cancel();
    _draftTimer = null;
    final pending = _pendingDraftDoc;
    _pendingDraftDoc = null;
    widget.window?.dispose();
    if (!_persistenceClosed) {
      _persistenceClosed = true;
      final needsFlush =
          (pending != null && draft.parent.existsSync()) ||
          persistence.hasPendingWrites;
      if (pending != null &&
          !persistence.isClosed &&
          draft.parent.existsSync()) {
        final seq = ++_draftSeq;
        unawaited(
          persistence
              .writeDraft(
                draft,
                pending.toJson(),
                seq: seq,
                recoveryHome: draft.parent.path != widget.home.path
                    ? widget.home
                    : null,
                private: true,
              )
              .then((_) {}, onError: (Object _) {}),
        );
      }
      if (needsFlush) {
        unawaited(
          persistence.close().whenComplete(() {
            draftLock?.closeSync();
            draftLock = null;
          }),
        );
      } else {
        draftLock?.closeSync();
        draftLock = null;
        unawaited(persistence.close());
      }
    }
    unawaited(bridge.stop());
    if (widget.initial == null) e.dispose();
    zoom.dispose();
    liveBounds.dispose();
    tabs.dispose();
    paneScroll.dispose();
    search.dispose();
    layerFilter.dispose();
    super.dispose();
  }

  void update(VoidCallback action) => setState(action);
  void tell(String text) {
    if (!mounted) return;
    setState(() => notice = text);
    notices.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void guard(VoidCallback action) {
    try {
      action();
    } catch (err) {
      tell('$err');
    }
  }

  void submit(List<Json> edits, String label) => guard(() {
    final token = e.token;
    final repeat =
        token == repeatToken &&
        edits.isNotEmpty &&
        edits.every(
          (op) =>
              op['op'] == 'move' ||
              op['op'] == 'patch' &&
                  asMap(op['props']).keys.every(
                    (k) => k == 'x' || k == 'y' || k == 'w' || k == 'h',
                  ),
        );
    final previous = repeat && e.selected.isNotEmpty
        ? bounds(e.selected).topLeft
        : null;
    e.apply(edits, label: label);
    if (edits.length == 1 && edits.first['op'] == 'duplicate') {
      repeatToken = e.token;
      repeatOffset = Offset(
        number(edits.first['dx'] ?? 16),
        number(edits.first['dy'] ?? 16),
      );
    } else if (previous != null && e.selected.isNotEmpty) {
      repeatOffset += bounds(e.selected).topLeft - previous;
      repeatToken = e.token;
    }
  });
  void run(String op, [Json args = const {}, String? label]) => submit([
    {'op': op, ...args},
  ], label ?? opLabels[op] ?? op);
  void patch(Json props, [Layer? l]) => run('patch', {
    'props': props,
    if (l != null) 'ids': [l.id],
  }, '修改属性');
  void pageAction(String action, [Json args = const {}]) {
    if (!reviewing &&
        !e.busy &&
        (action == 'add' || action == 'duplicate' || action == 'delete')) {
      pageSelections[e.current.pageId] = {...e.current.selection};
    }
    run('page', {'action': action, ...args}, '页面 · ${pageLabels[action]}');
  }

  void insert(String type, [Offset? point]) {
    if (reviewing) return;
    final offset = (e.page.layers.length % 8) * 12.0;
    final wanted = point ?? e.page.size.center(Offset(offset, offset));
    if (type.startsWith('block:')) {
      final block = StudioBlock.values.byName(type.substring(6));
      submit(
        placeBlock(block, e.page, e.current.doc.dark, wanted),
        '插入${block.title}',
      );
      update(() => hand = false);
      return;
    }
    final spec = catalog[type]!;
    final x = (wanted.dx - spec.w / 2)
        .clamp(0.0, math.max(0.0, e.page.width - spec.w))
        .round();
    final y = (wanted.dy - spec.h / 2)
        .clamp(0.0, math.max(0.0, e.page.height - spec.h))
        .round();
    run('add', {
      'type': type,
      'props': {'x': x, 'y': y},
    }, '添加${spec.title}');
    update(() => hand = false);
  }

  bool capturing = false;

  Future<Uint8List> capture({
    bool previewSize = false,
    double scale = 1,
    String? pageId,
  }) async {
    if (preview) invalid('请退出播放后再获取画布');
    if (capturing) invalid('正在渲染其他页面，请稍后重试');
    final design = e.visible.doc;
    final page = pageId == null
        ? e.page
        : design.pages.firstWhere(
            (p) => p.id == pageId,
            orElse: () => invalid('页面不存在'),
          );
    final ratio = previewSize
        ? math.min(1.0, 1440 / page.size.longestSide)
        : scale;
    capturing = true;
    try {
      return await captureDesignPage(context, design, page, ratio);
    } finally {
      capturing = false;
    }
  }

  Future<void> exportAllPng(double scale) => asyncTask(() async {
    if (capturing) invalid('正在渲染其他页面，请稍后重试');
    final design = e.current.doc;
    for (final page in design.pages) {
      pngSize(page, scale);
    }
    final parent = await getDirectoryPath();
    if (parent == null || !mounted) return;
    final directory = createPngExportDirectory(parent);
    final written = <File>[];
    capturing = true;
    try {
      for (final (i, page) in design.pages.indexed) {
        if (!mounted) invalid('编辑器已关闭');
        final file = File(
          '${directory.path}${Platform.pathSeparator}${exportPageName(page, i)}',
        );
        final bytes = await captureDesignPage(context, design, page, scale);
        atomicWrite(file, bytes);
        written.add(file);
      }
    } catch (_) {
      // Remove only files we created; never delete or overwrite unrelated data.
      for (final file in written) {
        if (file.existsSync()) file.deleteSync();
      }
      if (directory.existsSync() && directory.listSync().isEmpty) {
        directory.deleteSync();
      }
      rethrow;
    } finally {
      capturing = false;
    }
    tell('已导出 ${written.length} 张 PNG · ${directory.path}');
  });

  Future<void> asyncTask(Future<void> Function() fn) async {
    if (loading || e.busy || reviewing || preview) return;
    loading = true;
    e.busy = true;
    try {
      await fn();
    } catch (err) {
      tell('$err');
    } finally {
      e.busy = false;
      loading = false;
    }
  }

  Future<void> save([
    String ext = 'aether',
    bool choose = false,
    double pngScale = 1,
  ]) => asyncTask(() async {
    String? dest = ext == 'aether' && !choose ? path : null;
    if (ext == 'png') pngSize(e.page, pngScale);
    final fileType = XTypeGroup(label: ext.toUpperCase(), extensions: [ext]);
    final trackedPath = path;
    final revision = savedFileRevision;
    if (dest != null &&
        revision != null &&
        !await persistence.matchesRevision(File(dest), revision)) {
      if (!mounted ||
          await showAetherConfirmDialog(
                context: context,
                title: '检测到外部文件变更',
                message: '原设计文件已被其他程序修改或删除。为保护两个版本，请另存为其他文件。',
                confirmText: '另存为',
                cancelText: '取消',
              ) !=
              true ||
          !mounted) {
        return;
      }
      dest = null;
    }
    dest ??= (await getSaveLocation(
      suggestedName: '${e.page.name}.$ext',
      acceptedTypeGroups: [fileType],
    ))?.path;
    if (dest == null || !mounted) return;
    if (!dest.toLowerCase().endsWith('.$ext')) {
      dest += '.$ext';
      if (await File(dest).exists() &&
          mounted &&
          await showAetherConfirmDialog(
                context: context,
                title: '文件已存在',
                message: '覆盖 $dest？',
                confirmText: '覆盖',
                cancelText: '取消',
              ) !=
              true) {
        return;
      }
    }
    final target = File(dest);
    switch (ext) {
      case 'png':
        await persistence.writeBytes(target, await capture(scale: pngScale));
      case 'dart':
        await persistence.writeString(target, e.exportDart());
      default:
        final doc = e.current.doc;
        final expected =
            ext == 'aether' &&
                trackedPath != null &&
                sameDesignPath(trackedPath, dest)
            ? revision
            : null;
        final writtenRevision = await persistence.writeJson(
          target,
          doc.toJson(),
          expected: expected,
        );
        if (ext == 'aether') {
          path = dest;
          saved = doc;
          savedFileRevision = writtenRevision;
        }
    }
    tell('已保存  $dest');
  });
  Future<void> replace(String kind) => asyncTask(() async {
    if (dirty &&
        await showAetherConfirmDialog(
              context: context,
              title: '替换当前画布？',
              message: '当前设计尚未保存。继续前将创建本地恢复快照，可从版本历史找回。',
              confirmText: '备份并继续',
              cancelText: '取消',
            ) !=
            true) {
      return;
    }
    Design design;
    String? next;
    DesignFileRevision? nextRevision;
    if (kind == 'open') {
      final f = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(label: '设计文件', extensions: ['aether', 'json']),
        ],
      );
      if (f == null) return;
      final opened = await persistence.readDesignWithRevision(File(f.path));
      design = opened.design;
      if (f.path.toLowerCase().endsWith('.aether')) {
        next = f.path;
        nextRevision = opened.revision;
      }
    } else {
      design = kind == 'example'
          ? example()
          : kind == 'telemetry'
          ? telemetryExample()
          : Design();
    }
    if (!mounted) return;
    // The replacement is now known to be valid. Back up the dirty design
    // before changing any state or overwriting its recovery draft. A failed
    // snapshot aborts the replacement so the user can first save elsewhere.
    if (dirty) {
      try {
        await snapshotAsync(e.current.doc, '切换前');
      } catch (_) {
        invalid('无法创建恢复快照，当前设计未替换；请先另存为文件');
      }
    }
    path = next;
    savedFileRevision = nextRevision;
    unnamed = kind == 'telemetry'
        ? '示例 · 关节监测'
        : kind == 'example'
        ? '示例 · 工作站'
        : kind == 'open'
        ? '导入的设计'
        : '未命名设计';
    saved = kind == 'open' && next == null ? null : design;
    e.busy = false;
    pageCameras.clear();
    pageSelections.clear();
    collapsedLayerGroups.clear();
    layerRangeAnchor = null;
    revealedPage = null;
    e.replace(design);
    art.currentState?.reset();
  });
  Future<void> pickImage([Layer? l]) => asyncTask(() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: '图片',
          extensions: ['jpg', 'jpeg', 'png', 'webp'],
        ),
      ],
    );
    if (file == null || !mounted) return;
    if (await file.length() > 6000000) invalid('图片需小于 6 MB');
    final data = await file.readAsBytes();
    final buffer = await ui.ImmutableBuffer.fromUint8List(data);
    try {
      final desc = await ui.ImageDescriptor.encoded(buffer);
      try {
        if (desc.width * desc.height > 16000000) invalid('图片不能超过 1600 万像素');
      } finally {
        desc.dispose();
      }
    } finally {
      buffer.dispose();
    }
    if (!mounted) return;
    final props = {
      'asset': base64Encode(data),
      'name': file.name.length > 100 ? '图片' : file.name,
    };
    e.busy = false;
    if (l == null) {
      run('add', {
        'type': 'image',
        'props': {...props, 'x': 48, 'y': 48},
      }, '插入图片');
    } else {
      patch(props, l);
    }
  });
  void copy() => guard(() {
    if (e.selected.isEmpty || reviewing || e.busy) return;
    final fragment = StudioFragment.fromSelection(e.page, e.current.selection);
    publishClipboard(fragment, fragment.encode());
  });

  void cut() => guard(() {
    if (e.selected.isEmpty || reviewing || e.busy) return;
    final fragment = StudioFragment.fromSelection(e.page, e.current.selection);
    final serial = fragment.encode();
    final version = e.token;
    run('delete');
    if (version != e.token) publishClipboard(fragment, serial);
  });

  void publishClipboard(StudioFragment fragment, String serial) {
    clipboard = fragment;
    clipboardSerial = serial;
    pasteCount = 0;
    pastePageId = null;
    final generation = ++clipboardGeneration;
    clipboardWriteFailed = false;
    tell('已复制 ${fragment.layers.length} 个组件');
    // Preserve order if two copies are issued quickly.
    clipboardWrite = clipboardWrite.then((_) async {
      try {
        await Clipboard.setData(ClipboardData(text: serial))
            .timeout(const Duration(seconds: 2));
      } catch (_) {
        if (generation == clipboardGeneration) {
          clipboardWriteFailed = true;
          if (mounted) tell('已复制到本窗口；系统剪贴板不可用');
        }
      }
    });
  }

  void paste({Offset? at, bool inPlace = false}) {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(readAndPaste(at: at, inPlace: inPlace));
  }

  Future<void> readAndPaste({Offset? at, required bool inPlace}) async {
    if (reviewing || e.busy || loading || preview || readingClipboard) return;
    final version = e.token;
    final pageId = e.current.pageId;
    final generation = clipboardGeneration;
    readingClipboard = true;
    try {
      await clipboardWrite;
      String? serial;
      var fallback = false;
      try {
        serial = (await Clipboard.getData(
          Clipboard.kTextPlain,
        ).timeout(const Duration(seconds: 2)))?.text;
      } catch (_) {
        // Only an unavailable platform gets the in-memory fallback.
        fallback = true;
        serial = clipboardSerial;
      }
      if (clipboardWriteFailed &&
          (serial == null || !serial.startsWith(studioClipboardPrefix))) {
        fallback = true;
        serial = clipboardSerial;
      }
      if (!mounted) return;
      if (version != e.token ||
          pageId != e.current.pageId ||
          generation != clipboardGeneration ||
          reviewing ||
          e.busy ||
          loading ||
          preview ||
          typing) {
        tell('画布已更新，请重新粘贴');
        return;
      }
      if (serial == null || serial.isEmpty) invalid('剪贴板没有可粘贴的图层');
      final fragment = serial == clipboardSerial && clipboard != null
          ? clipboard!
          : StudioFragment.decode(serial);
      if (serial != clipboardSerial || pastePageId != pageId) pasteCount = 0;
      clipboard = fragment;
      clipboardSerial = serial;
      pastePageId = pageId;
      if (!fallback) clipboardWriteFailed = false;

      final r = bounds(fragment.layers);
      final step = (pasteCount + 1) * 16.0;
      Offset offset = at != null
          ? at - r.topLeft
          : inPlace
          ? Offset.zero
          : Offset(step, step);
      if (!inPlace) {
        double fit(double value, double start, double length, double limit) {
          if (length > limit) return -start;
          if (value + start + length <= limit && value + start >= 0) {
            return value;
          }
          return at != null
              ? (value + start).clamp(0.0, limit - length) - start
              : ((value + start) % (limit - length + 1)).floorToDouble() -
                    start;
        }

        offset = Offset(
          fit(offset.dx, r.left, r.width, e.page.width),
          fit(offset.dy, r.top, r.height, e.page.height),
        );
      }
      final previous = e.token;
      run('paste', {
        // Pasting is independent of the existing selection (including locks).
        'ids': <String>[],
        'layers': fragment.layers.map((l) => l.toJson()).toList(),
        'dx': offset.dx, 'dy': offset.dy,
        if (fragment.flows.isNotEmpty)
          'flows': {
            for (final entry in fragment.flows.entries)
              entry.key: entry.value.toJson(),
          },
      });
      if (!inPlace && at == null && previous != e.token) pasteCount++;
    } catch (err) {
      if (mounted) tell('$err');
    } finally {
      readingClipboard = false;
    }
  }

  void paintFormat() {
    if (brush == null) {
      if (e.selected.isEmpty) return;
      final props = e.selected.first.p;
      update(
        () => brush = {
          for (final k in styleKeys)
            if (props.containsKey(k)) k: props[k],
        },
      );
      tell('已取样，选中目标后再次点击格式刷');
      return;
    }
    final ops = <Json>[];
    for (final l in e.selected) {
      final props = {
        for (final k in brush!.keys)
          if (l.p.containsKey(k) &&
              (choices(k, l.type).isEmpty ||
                  choices(k, l.type).contains(brush![k])))
            k: brush![k],
      };
      if (props.isNotEmpty) {
        ops.add({
          'op': 'patch',
          'ids': [l.id],
          'props': props,
        });
      }
    }
    if (ops.isNotEmpty) submit(ops, '格式刷');
    update(() => brush = null);
  }

  Future<void> windowTransition = Future.value();
  Future<void> syncFullscreen(bool active) async {
    final win = widget.window;
    if (win == null) return;
    if (active) {
      if (await win.attach()) await win.setFullScreen(true);
    } else if (win.attached) {
      try {
        await win.setFullScreen(false);
      } finally {
        await win.detach();
      }
    }
  }

  void play(bool active) {
    if (reviewing || (active && e.busy)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    update(() {
      preview = active;
      e.busy = active;
      if (!active) revealedPage = null;
    });
    if (!active) revealPageTab();
    windowTransition = windowTransition
        .then((_) => syncFullscreen(active))
        .catchError((Object error) {
          if (mounted) tell('全屏切换失败 $error');
        });
  }

  bool keys(KeyEvent event) {
    if (event is KeyUpEvent ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent == false) {
      return false;
    }
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.escape && art.currentState?.dragging == true) {
      art.currentState!.cancelDrag();
      return true;
    }
    if (preview) {
      if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.f5) {
        if (event is KeyDownEvent) play(false);
        return true;
      }
      return false;
    }
    if (event is KeyDownEvent &&
        k == LogicalKeyboardKey.keyK &&
        HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isShiftPressed &&
        !HardwareKeyboard.instance.isAltPressed &&
        !e.busy &&
        !reviewing &&
        !loading) {
      if (palette.isOpen) {
        palette.close();
      } else {
        openPalette();
      }
      return true;
    }
    // The palette owns keyboard navigation and text while it is open.
    if (palette.isOpen) return false;
    if (typing &&
        !e.busy &&
        !reviewing &&
        (k == LogicalKeyboardKey.f5 ||
            HardwareKeyboard.instance.isControlPressed &&
                k == LogicalKeyboardKey.keyS)) {
      final shift = HardwareKeyboard.instance.isShiftPressed;
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (k == LogicalKeyboardKey.f5) {
          play(true);
        } else {
          unawaited(save('aether', shift));
        }
      });
      return true;
    }
    if (e.busy || reviewing || typing) {
      return false;
    }
    final mods = HardwareKeyboard.instance;
    final shift = mods.isShiftPressed;
    if (mods.isControlPressed) {
      switch (k) {
        case LogicalKeyboardKey.keyS:
          unawaited(save('aether', shift));
        case LogicalKeyboardKey.keyO:
          unawaited(replace('open'));
        case LogicalKeyboardKey.keyN:
          unawaited(replace('new'));
        case LogicalKeyboardKey.keyZ:
          guard(() => shift ? e.redo() : e.undo());
        case LogicalKeyboardKey.keyY:
          guard(e.redo);
        case LogicalKeyboardKey.keyA:
          e.select(
            e.page.layers.where((l) => !l.hidden && !l.locked).map((l) => l.id),
          );
        case LogicalKeyboardKey.keyG:
          run(shift ? 'ungroup' : 'group');
        case LogicalKeyboardKey.keyD:
          duplicate();
        case LogicalKeyboardKey.bracketLeft:
          run('order', {'direction': shift ? 'back' : 'down'});
        case LogicalKeyboardKey.bracketRight:
          run('order', {'direction': shift ? 'front' : 'up'});
        case LogicalKeyboardKey.keyL:
          if (e.selected.isNotEmpty) {
            patch({'locked': !e.selected.every((l) => l.locked)});
          }
        case LogicalKeyboardKey.keyB:
          if (e.selected.isNotEmpty &&
              e.selected.every((l) => l.type == 'text')) {
            patch({'bold': !e.selected.every((l) => l.flag('bold'))});
          }
        case LogicalKeyboardKey.pageUp:
          cyclePage(-1);
        case LogicalKeyboardKey.pageDown:
          cyclePage(1);
        case LogicalKeyboardKey.digit1:
          art.currentState?.zoomToSelection();
        case LogicalKeyboardKey.digit2:
          art.currentState?.setScale(1);
        case LogicalKeyboardKey.equal:
        case LogicalKeyboardKey.numpadAdd:
          art.currentState?.scaleBy(1.25);
        case LogicalKeyboardKey.minus:
        case LogicalKeyboardKey.numpadSubtract:
          art.currentState?.scaleBy(.8);
        case LogicalKeyboardKey.keyC:
          copy();
        case LogicalKeyboardKey.keyX:
          cut();
        case LogicalKeyboardKey.keyV:
          paste(inPlace: shift);
        case LogicalKeyboardKey.digit0:
          art.currentState?.reset();
        default:
          return false;
      }
      return true;
    }
    final arrows = {
      LogicalKeyboardKey.arrowLeft: Offset(-1, 0),
      LogicalKeyboardKey.arrowRight: Offset(1, 0),
      LogicalKeyboardKey.arrowUp: Offset(0, -1),
      LogicalKeyboardKey.arrowDown: Offset(0, 1),
    };
    if (arrows.containsKey(k) && e.selected.isNotEmpty) {
      if (e.selected.length == 1) {
        final layer = e.selected.single;
        final flow = e.page.flows[layer.group];
        if (flow != null) {
          final d = arrows[k]!;
          final delta = flow.axis == 'row' ? d.dx : d.dy;
          if (delta != 0) moveFlowChild(layer.id, delta.toInt());
          return true;
        }
      }
      final d = arrows[k]! * (shift ? 10.0 : 1.0);
      final token = e.token;
      guard(() => e.nudge(d, repeat: event is KeyRepeatEvent));
      if (token == repeatToken && e.token != token) {
        repeatOffset += d;
        repeatToken = e.token;
      }
      return true;
    }
    switch (k) {
      case LogicalKeyboardKey.tab:
        cycleSelection(shift);
      case LogicalKeyboardKey.f2:
        if (e.selected.length == 1 && !e.selected.single.locked) {
          editLayer(e.selected.single);
        }
      case LogicalKeyboardKey.escape:
        e.select({});
        update(() {
          hand = false;
          brush = null;
        });
      case LogicalKeyboardKey.f5:
        if (event is KeyDownEvent) play(true);
      case LogicalKeyboardKey.delete:
        if (e.selected.isNotEmpty) run('delete');
      default:
        return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    key: notices,
    child: Scaffold(
      body: AetherCommandPalette(
        controller: palette,
        searchHintText: '搜索命令、组件或页面',
        emptyText: '没有匹配的命令',
        enableShortcut: false,
        model: commandModel(),
        child: preview ? player() : shell(),
      ),
    ),
  );
}

const opLabels = {
  'add': '新增组件',
  'delete': '删除',
  'duplicate': '创建副本',
  'paste': '粘贴',
  'move': '微调位置',
  'align': '对齐与分布',
  'flow': '自动布局',
  'order': '调整层级',
  'group': '组合',
  'ungroup': '取消组合',
  'theme': '主题设置',
  'resizePage': '画布设置',
};
const pageLabels = {
  'add': '新建',
  'delete': '删除',
  'duplicate': '复制',
  'rename': '重命名',
  'move': '排序',
};
const styleKeys = [
  'color',
  'font',
  'bold',
  'align',
  'tone',
  'radius',
  'pill',
  'variant',
  'thickness',
  'opacity',
  'stroke',
  'strokeWidth',
  'italic',
  'underline',
  'tracking',
  'lineHeight',
  'border',
];
