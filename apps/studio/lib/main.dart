import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_ui/aether_ui.dart';
import 'package:aether_window/aether_window.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'src/bridge.dart';
import 'src/canvas.dart';
import 'src/example.dart';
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
  final captureKey = GlobalKey();
  final zoom = ValueNotifier<double>(1);
  final liveBounds=ValueNotifier<Rect?>(null);
  final paneScroll = ScrollController();
  final tabs = ScrollController();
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
  Future<List<File>> listSavedFrames() => persistence.listSnapshots(snapshots);

  Future<void> snapshotAsync(Design doc, String reason) {
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final file = File('${snapshots.path}/$stamp-$reason.aether');
    return persistence.writeSnapshot(file, doc.toJson());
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
        if (!dir.existsSync()) dir.createSync(recursive: true);
        final handle = File('${dir.path}/draft.lock')
            .openSync(mode: FileMode.append);
        try {
          handle.lockSync(FileLock.exclusive);
          draftLock = handle;
        } on FileSystemException {
          handle.closeSync();
          notice = '另一实例正在编辑。本窗口草稿保存至 snapshots';
          return File(
            '${snapshots.path}/${DateTime.now().toIso8601String().replaceAll(':', '-')}-$pid.aether',
          );
        }
      } on FileSystemException {
        notice = '无法锁定恢复文件，请及时另存为';
      }
    }
    return File('${dir.path}/draft.aether');
  }

  Design? recorded, saved;
  String? path;
  String unnamed = '示例 · 工作站';
  bool snap = true,
      grid = false,
      hand = false,
      preview = false,
      responsive = false;
  bool left = true, right = true, loading = false;
  int tab = 0;
  String filter = '', notice = '';
  List<Json> clipboard = [];
  int pasteCount = 0;
  String? repeatToken;
  Offset repeatOffset = const Offset(16, 16);
  String alignmentRef = 'selection';
  String? keyLayer;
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
      home: widget.home,
      fallback: widget.roots,
      editing: () => typing || ModalRoute.of(context)?.isCurrent == false,
    );
    e.addListener(changed);
    HardwareKeyboard.instance.addHandler(keys);
    _lifecycle = AppLifecycleListener(
      onExitRequested: () async {
        await flushPersistence(close: true);
        return ui.AppExitResponse.exit;
      },
    );
    if (widget.initial == null) {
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
      await persistence.writeDraft(draft, doc.toJson(), seq: seq);
      if (mounted && seq == _draftSeq) {
        setState(() {
          notice = widget.home.path == widget.roots.first.path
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
        await persistence.writeDraft(draft, pending.toJson(), seq: seq);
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
              .writeDraft(draft, pending.toJson(), seq: seq)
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
    run('page', {'action': action, ...args}, '页面 · ${pageLabels[action]}');
    if (action == 'add' || action == 'duplicate' || action == 'move') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && tabs.hasClients) {
          tabs.jumpTo(
            (e.current.doc.pages.indexOf(e.page) * 112.0).clamp(
              0.0,
              tabs.position.maxScrollExtent,
            ),
          );
        }
      });
    }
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

  Future<Uint8List> capture({bool previewSize = false}) async {
    if (preview) invalid('请退出播放后再获取画布');
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    final b = captureKey.currentContext?.findRenderObject();
    if (b is! RenderRepaintBoundary || !b.hasSize) invalid('画布不可用');
    final ratio = previewSize ? math.min(1.0, 1440 / b.size.longestSide) : 1.0;
    final img = await b.toImage(pixelRatio: ratio);
    try {
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) invalid('PNG 编码失败');
      return bytes.buffer.asUint8List();
    } finally {
      img.dispose();
    }
  }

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

  Future<void> save([String ext = 'aether', bool choose = false]) => asyncTask(
    () async {
      String? dest = ext == 'aether' && !choose ? path : null;
      final fileType = XTypeGroup(label: ext.toUpperCase(), extensions: [ext]);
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
          await persistence.writeBytes(target, await capture());
        case 'dart':
          await persistence.writeString(target, e.exportDart());
        default:
          final doc = e.current.doc;
          await persistence.writeJson(target, doc.toJson());
          if (ext == 'aether') {
            path = dest;
            saved = doc;
          }
      }
      tell('已保存  $dest');
    },
  );
  Future<void> replace(String kind) => asyncTask(() async {
    if (dirty &&
        await showAetherConfirmDialog(
              context: context,
              title: '替换当前画布？',
              message: '当前设计还未保存为文件。继续会覆盖恢复草稿。',
              confirmText: '继续',
              cancelText: '取消',
            ) !=
            true) {
      return;
    }
    Design design;
    String? next;
    if (kind == 'open') {
      final f = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(label: '设计文件', extensions: ['aether', 'json']),
        ],
      );
      if (f == null) return;
      design = await readDesignAsync(File(f.path));
      if (f.path.toLowerCase().endsWith('.aether')) next = f.path;
    } else {
      design = kind == 'example'
          ? example()
          : kind == 'telemetry'
          ? telemetryExample()
          : Design();
    }
    if (!mounted) return;
    path = next;
    unnamed = kind == 'telemetry'
        ? '示例 · 关节监测'
        : kind == 'example'
        ? '示例 · 工作站'
        : kind == 'open'
        ? '导入的设计'
        : '未命名设计';
    saved = kind == 'open' && next == null ? null : design;
    e.busy = false;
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
  void copy() {
    if (e.selected.isEmpty) return;
    pasteCount = 0;
    clipboard = [for (final l in e.selected) l.clone().toJson()];
    tell('已复制 ${clipboard.length} 个组件');
  }

  void paste({Offset? at, bool inPlace = false}) {
    if (clipboard.isEmpty) return;
    final r = bounds(clipboard.map(Layer.parse));
    final step = (pasteCount + 1) * 16.0;
    Offset offset = at != null
        ? at - r.topLeft
        : inPlace
        ? Offset.zero
        : Offset(step, step);
    if (!inPlace) {
      double fit(double value, double start, double length, double limit) {
        if (length > limit) return -start;
        if (value + start + length <= limit && value + start >= 0) return value;
        return at != null
            ? (value + start).clamp(0.0, limit - length) - start
            : ((value + start) % (limit - length + 1)).floorToDouble() - start;
      }

      offset = Offset(
        fit(offset.dx, r.left, r.width, e.page.width),
        fit(offset.dy, r.top, r.height, e.page.height),
      );
    }
    final previous = e.token;
    run('paste', {'layers': clipboard, 'dx': offset.dx, 'dy': offset.dy});
    if (!inPlace && at == null && previous != e.token) pasteCount++;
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
    });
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
          if (e.selected.isNotEmpty)
            patch({'locked': !e.selected.every((l) => l.locked)});
        case LogicalKeyboardKey.keyB:
          if (e.selected.isNotEmpty &&
              e.selected.every((l) => l.type == 'text'))
            patch({'bold': !e.selected.every((l) => l.flag('bold'))});
        case LogicalKeyboardKey.digit1:
          art.currentState?.zoomToSelection();
        case LogicalKeyboardKey.equal:
        case LogicalKeyboardKey.numpadAdd:
          art.currentState?.scaleBy(1.25);
        case LogicalKeyboardKey.minus:
        case LogicalKeyboardKey.numpadSubtract:
          art.currentState?.scaleBy(.8);
        case LogicalKeyboardKey.keyC:
          copy();
        case LogicalKeyboardKey.keyX:
          copy();
          run('delete');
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
      final d = arrows[k]! * (shift ? 10.0 : 1.0);
      run('move', {'dx': d.dx, 'dy': d.dy});
      return true;
    }
    switch (k) {
      case LogicalKeyboardKey.tab:
        cycleSelection(shift);
      case LogicalKeyboardKey.f2:
        if (e.selected.length == 1 && !e.selected.single.locked)
          editLayer(e.selected.single);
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
    child: Scaffold(body: preview ? player() : shell()),
  );
}

const opLabels = {
  'add': '新增组件',
  'delete': '删除',
  'duplicate': '创建副本',
  'paste': '粘贴',
  'move': '微调位置',
  'align': '对齐与分布',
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
