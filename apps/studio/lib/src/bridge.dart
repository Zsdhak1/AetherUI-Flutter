import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:aether_designer/aether_designer.dart';

import 'storage.dart';

export 'storage.dart';

class StudioBridge {
  StudioBridge(
    this.editor,
    this.capture, {
    Directory? home,
    List<Directory>? fallback,
    this.editing,
  }) : home = home ?? chooseHome(studioRoots()),
       fallback = fallback ?? (home == null ? studioRoots() : []);
  final Directory home;
  final List<Directory> fallback;
  File? _published;
  final bool Function()? editing;
  final Editor editor;
  final Future<Uint8List> Function() capture;
  HttpServer? _server;
  String _secret = '';
  bool _starting = false;
  bool get active => _server != null;
  File get descriptor => _published ?? File('${home.path}/bridge-$pid.json');
  void _publish(List<int> payload) {
    final visited = <String>{};
    for (final directory in [home, ...fallback]) {
      final path = directory.absolute.path;
      final key = Platform.isWindows ? path.toLowerCase() : path;
      if (!visited.add(key)) continue;
      final file = File('${directory.path}/bridge-$pid.json');
      try {
        atomicWrite(file, payload, private: true);
        _published = file;
        return;
      } on FileSystemException {
        continue;
      }
    }
    throw const FileSystemException(
      '无法写入本机协作文件。请先另存设计，再从资源管理器启动 Studio，检查用户数据目录是否可写。',
    );
  }

  Future<void> start() async {
    if (active || _starting) return;
    _starting = true;
    try {
      await _start();
    } finally {
      _starting = false;
    }
  }

  Future<void> _start() async {
    editor.reviewAI = true;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _secret = uid() + uid() + uid();
    try {
      _publish(
        utf8.encode(
          jsonEncode({'pid': pid, 'port': server.port, 'key': _secret}),
        ),
      );
      _server = server;
      server.idleTimeout = const Duration(seconds: 5);
      server.listen((request) => unawaited(_respond(request)));
    } catch (_) {
      await server.close(force: true);
      rethrow;
    }
  }

  Future<void> stop() async {
    final server = _server;
    if (server == null) return;
    _server = null;
    _secret = '';
    try {
      if (descriptor.existsSync()) descriptor.deleteSync();
    } finally {
      await server.close(force: true);
    }
  }

  Future<void> _respond(HttpRequest req) async {
    final res = req.response;
    final session = _server;
    res.headers.contentType = ContentType.json;
    try {
      if (!active ||
          req.method != 'POST' ||
          req.uri.path != '/v1' ||
          req.headers['origin'] != null ||
          req.headers['authorization']?.singleOrNull != 'Bearer $_secret') {
        res.statusCode = 403;
        return;
      }
      if (req.contentLength < 0 || req.contentLength > 256 * 1024) {
        res.statusCode = 413;
        return;
      }
      final body = asMap(
        jsonDecode(
          await utf8.decoder
              .bind(req)
              .join()
              .timeout(const Duration(seconds: 5)),
        ),
      );
      if (!active || !identical(session, _server)) invalid('协作已关闭');
      res.write(
        jsonEncode(await call(str(body['method']), asMap(body['args']))),
      );
    } catch (e) {
      res.statusCode = 400;
      res.write(jsonEncode({'error': e.toString()}));
    } finally {
      try {
        await res.close();
      } on IOException {
        /* Client disconnected. */
      }
    }
  }

  Json _state() => {
    'revision': editor.token,
    'pageId': editor.page.id,
    'selectedIds': editor.visible.selection.toList(),
    'scope': editor.restrictAI ? 'selection' : 'page',
    'flowRequiresReview': true,
    'review': editor.reviewAI,
    'pending': editor.pending?.label,
    'view': editor.before
        ? 'original'
        : editor.pending != null
        ? 'proposal'
        : 'committed',
  };
  Json _element(Layer l) => {
    ...l.toJson(),
    'props': {...l.p}..remove('asset'),
  };
  Future<Json> call(String name, Json args) async {
    final e = editor;
    if ((name == 'apply_edits' || name == 'undo_transaction') &&
        editing?.call() == true) {
      invalid('本机正在输入或打开了对话框，请稍后重试');
    }
    if (e.busy) invalid('正在进行本地操作，请稍后再试');
    switch (name) {
      case 'get_document':
        return {
          ..._state(),
          'version': 2,
          'seed': e.visible.doc.seed,
          'dark': e.visible.doc.dark,
          'variant': e.visible.doc.variant,
          'contrastLevel': e.visible.doc.contrastLevel,
          'density': e.visible.doc.density,
          'surfacePreset': e.visible.doc.surfacePreset,
          'backlightMode': e.visible.doc.backlightMode,
          'backlightTone': e.visible.doc.backlightTone,
          'backlightIntensity': e.visible.doc.backlightIntensity,
          if (e.visible.doc.components.isNotEmpty)
            'components': {
              for (final entry in e.visible.doc.components.entries)
                entry.key: {
                  'id': entry.value.id,
                  'name': entry.value.name,
                  'width': entry.value.width,
                  'height': entry.value.height,
                  'layers': entry.value.layers.map(_element).toList(),
                  if (entry.value.flows.isNotEmpty)
                    'flows': {
                      for (final f in entry.value.flows.entries)
                        f.key: f.value.toJson(),
                    },
                },
            },
          'pages': [
            for (final p in e.visible.doc.pages)
              {
                'id': p.id,
                'name': p.name,
                'width': p.width,
                'height': p.height,
                'background': p.background,
                'layers': p.layers.map(_element).toList(),
                if (p.flows.isNotEmpty)
                  'flows': {
                    for (final entry in p.flows.entries)
                      entry.key: entry.value.toJson(),
                  },
              },
          ],
        };
      case 'get_selection':
        return {
          ..._state(),
          'layers': e.selected.map(_element).toList(),
          if (e.page.flows.isNotEmpty)
            'flows': {
              for (final entry in e.page.flows.entries)
                if (entry.value.members.any(e.visible.selection.contains))
                  entry.key: entry.value.toJson(),
            },
        };
      case 'list_components':
        return {
          ..._state(),
          'components': {
            for (final item in catalog.entries)
              item.key: {
                'title': item.value.title,
                'defaults': Layer(item.key).p,
                'choices': {
                  for (final key in [
                    ...item.value.props.keys,
                    'anchorX',
                    'anchorY',
                  ])
                    if (choices(key, item.key).isNotEmpty)
                      key: choices(key, item.key),
                },
              },
          },
        };
      case 'get_canvas_preview':
        final token = e.token;
        final png = await capture();
        if (token != e.token) invalid('画布已更新，请重新获取');
        return {..._state(), 'png': base64Encode(png)};
      case 'validate_layout':
        return {..._state(), 'issues': e.issues()};
      case 'export_flutter':
        return {..._state(), 'dart': e.exportDart()};
      case 'undo_transaction':
        e.undo(ai: true, expected: str(args['revision']));
      case 'apply_edits':
        final operations = asList(args['edits']).map(asMap).toList();
        e.apply(
          operations,
          expected: str(args['revision']),
          label: str(args['label']),
          ai: true,
        );
      default:
        invalid('未知工具');
    }
    return {
      ..._state(),
      'status': e.pending == null ? 'committed' : 'waiting_for_user_review',
    };
  }
}
