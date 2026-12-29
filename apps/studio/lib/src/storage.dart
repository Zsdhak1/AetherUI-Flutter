import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:aether_designer/aether_designer.dart';

bool get _isPosix => !Platform.isWindows;

ProcessResult _runPosix(String command, List<String> args) {
  try {
    return Process.runSync(command, args);
  } on ProcessException catch (e) {
    // Treat a missing utility like an inaccessible storage location.
    throw FileSystemException(e.message, command);
  }
}

int? _readUid(String command, List<String> args) {
  try {
    final result = _runPosix(command, args);
    if (result.exitCode == 0) {
      return int.tryParse((result.stdout as String).trim());
    }
  } on FileSystemException {
    // Without a verified owner we cannot use this directory.
  }
  return null;
}

final int? _currentPosixUid = _isPosix ? _readUid('id', ['-u']) : null;

void _chmodPosix(String path, String mode) {
  final result = _runPosix('chmod', [mode, File(path).absolute.path]);
  if (result.exitCode != 0) {
    throw FileSystemException(
      'Failed to set permissions ($mode): ${result.stderr}'.trim(),
      path,
    );
  }
}

String _joinPath(String base, List<String> segments) {
  var path = Directory(base).absolute.path;
  final sep = Platform.pathSeparator;
  while (path.length > 1 && (path.endsWith('/') || path.endsWith(sep))) {
    path = path.substring(0, path.length - 1);
  }
  if (path == sep) return '$sep${segments.join(sep)}';
  return [path, ...segments].join(sep);
}

bool isOwnedStudioDirectory(Directory dir) {
  if (FileSystemEntity.typeSync(dir.path, followLinks: false) !=
      FileSystemEntityType.directory) {
    return false;
  }
  if (!_isPosix) return true;
  final currentUid = _currentPosixUid;
  if (currentUid == null) return false;
  final owner = _readUid('stat', [
    Platform.isMacOS ? '-f' : '-c',
    '%u',
    dir.absolute.path,
  ]);
  return owner == currentUid;
}

void _ensurePrivateDirectory(Directory dir) {
  if (_isPosix && _currentPosixUid == null) {
    throw FileSystemException('无法确认当前用户身份', dir.path);
  }
  final type = FileSystemEntity.typeSync(dir.path, followLinks: false);
  if (type == FileSystemEntityType.notFound) {
    if (_isPosix) {
      final parent = dir.parent;
      if (parent.path != dir.path && !parent.existsSync()) {
        parent.createSync(recursive: true);
      }
      final result = _runPosix('mkdir', ['-m', '700', dir.absolute.path]);
      if (result.exitCode != 0 &&
          FileSystemEntity.typeSync(dir.path, followLinks: false) !=
              FileSystemEntityType.directory) {
        throw FileSystemException(
          'Failed to create private directory: ${result.stderr}'.trim(),
          dir.path,
        );
      }
    } else {
      dir.createSync(recursive: true);
    }
  }

  // Recheck after mkdir, including when another instance created it first.
  if (!isOwnedStudioDirectory(dir)) {
    throw FileSystemException('无法确认目录归属，或目录为符号链接', dir.path);
  }
  if (_isPosix && (dir.statSync().mode & 0x1ff) != 0x1c0) {
    _chmodPosix(dir.path, '700');
  }
}

/// Keep these roots in sync with tools/aether_mcp/studio.mjs. Never put the
/// session key beside a design, in the source tree or beside the executable.
List<Directory> studioRoots({
  Map<String, String>? environment,
  String? temp,
  String? operatingSystem,
  int? uid,
}) {
  final env = environment ?? Platform.environment;
  final os = operatingSystem ?? Platform.operatingSystem;
  final isWindows = os == 'windows';
  final isMacOS = os == 'macos';
  final isPosix = !isWindows;
  final effectiveUid = uid ?? (isPosix ? _currentPosixUid : null);

  final seen = <String>{};
  final result = <Directory>[];

  void addCandidate(String? base, List<String> segments) {
    if (base == null || base.trim().isEmpty) return;
    final dir = Directory(_joinPath(base, segments));
    final key = isWindows ? dir.path.toLowerCase() : dir.path;
    if (seen.add(key)) result.add(dir);
  }

  addCandidate(env['LOCALAPPDATA'], const ['AetherStudio']);
  addCandidate(env['APPDATA'], const ['AetherStudio']);

  if (isMacOS) {
    addCandidate(env['HOME'], const [
      'Library',
      'Application Support',
      'AetherStudio',
    ]);
  } else if (isPosix) {
    addCandidate(env['XDG_RUNTIME_DIR'], const ['AetherStudio']);
    addCandidate(env['XDG_STATE_HOME'], const ['AetherStudio']);
    addCandidate(env['HOME'], const ['.local', 'state', 'AetherStudio']);
  }

  final tempLeaf = isPosix && effectiveUid != null
      ? 'AetherStudio-$effectiveUid'
      : 'AetherStudio';
  addCandidate(temp ?? Directory.systemTemp.path, [tempLeaf]);
  return result;
}

const maxDesignFileBytes = 40000000;

/// An exact on-disk revision, including whitespace. The size limit is the
/// same as the editor's import limit. Never infer safety from mtime alone.
class DesignFileRevision {
  DesignFileRevision(List<int> bytes)
    : _bytes = Uint8List.fromList(bytes).asUnmodifiableView();
  final Uint8List _bytes;

  factory DesignFileRevision.read(File file) {
    if (file.lengthSync() > maxDesignFileBytes) invalid('文件超过 40 MB');
    final bytes = file.readAsBytesSync();
    if (bytes.length > maxDesignFileBytes) invalid('文件超过 40 MB');
    return DesignFileRevision(bytes);
  }

  Design decode() => Design.parse(jsonDecode(utf8.decode(_bytes)));

  bool matches(File file) {
    if (!file.existsSync() || file.lengthSync() != _bytes.length) return false;
    final actual = file.readAsBytesSync();
    if (actual.length != _bytes.length) return false;
    for (var i = 0; i < actual.length; i++) {
      if (actual[i] != _bytes[i]) return false;
    }
    return true;
  }
}

bool sameDesignPath(String first, String second) {
  String canonical(String value) {
    final path = File(value).absolute.uri.normalizePath().toFilePath();
    return Platform.isWindows ? path.toLowerCase() : path;
  }

  if (canonical(first) == canonical(second)) return true;
  // Also recognize existing aliases/symlinks, without requiring them to exist.
  try {
    return FileSystemEntity.identicalSync(first, second);
  } on FileSystemException {
    return false;
  }
}

/// Only Studio's own storage may tighten permissions on the parent directory.
void atomicWrite(
  File file,
  List<int> bytes, {
  DesignFileRevision? expected,
  bool private = false,
}) {
  final temp = File('${file.path}.$pid.${uid()}.tmp');
  if (private) {
    _ensurePrivateDirectory(file.parent);
    if (FileSystemEntity.typeSync(file.path, followLinks: false) ==
        FileSystemEntityType.link) {
      throw FileSystemException('拒绝覆盖符号链接', file.path);
    }
    // Never clean up a pre-existing file if exclusive creation fails.
    temp.createSync(exclusive: true);
  } else if (!file.parent.existsSync()) {
    file.parent.createSync(recursive: true);
  }
  try {
    if (private && _isPosix) _chmodPosix(temp.path, '600');
    temp.writeAsBytesSync(bytes, flush: true);
    // Check again after writing the temporary bytes, immediately before
    // replacing the destination. Never overwrite a detected external edit.
    if (expected != null && !expected.matches(file)) {
      invalid('文件已被外部修改或删除，请另存为其他文件');
    }
    temp.renameSync(file.path);
  } finally {
    if (temp.existsSync()) temp.deleteSync();
  }
}

/// Probe the same create/write/rename operations as the bridge and autosave.
/// Prefer the last usable draft when a previously denied path becomes writable.
Directory chooseHome(List<Directory> roots) {
  if (roots.isEmpty) throw ArgumentError('没有候选路径');
  final ordered = [...roots];
  DateTime? latest;
  for (final dir in roots) {
    try {
      if (!isOwnedStudioDirectory(dir)) continue;
      final draft = File('${dir.path}/draft.aether');
      if (FileSystemEntity.typeSync(draft.path, followLinks: false) !=
          FileSystemEntityType.file) {
        continue;
      }
      final modified = draft.lastModifiedSync();
      if (latest == null || modified.isAfter(latest)) {
        latest = modified;
        ordered
          ..remove(dir)
          ..insert(0, dir);
      }
    } on FileSystemException {
      continue;
    }
  }
  for (final dir in ordered) {
    final probe = File('${dir.path}/.write-test-$pid-${uid()}');
    try {
      if (FileSystemEntity.isLinkSync('${dir.path}/draft.aether')) continue;
      atomicWrite(probe, [1], private: true);
      probe.deleteSync();
      return dir;
    } on FileSystemException {
      continue;
    }
  }
  // The editor can still work in memory and save to a manually selected file.
  return roots.first;
}

/// Dedicated long-lived persistence worker isolate for Studio.
///
/// Offloads JSON serialization, atomic `flush: true` disk writes, file reads,
/// `jsonDecode`, and snapshot directory scans off the Flutter UI isolate.
/// Draft writes are coalesced by sequence number while explicit snapshots,
/// manual saves, reads, and flushes execute in strict FIFO order.
class StudioPersistenceWorker {
  static const int maxDesignBytes = maxDesignFileBytes;

  ReceivePort? _responses;
  Isolate? _isolate;
  SendPort? _readyPort;
  Completer<SendPort>? _workerPort;
  final List<Map<String, Object?>> _preStartQueue = [];
  final Map<int, Completer<Object?>> _pending = {};
  int _nextId = 0;
  int _pendingWriteCount = 0;
  bool _closed = false;
  Future<void>? _closing;

  bool get isClosed => _closed;
  bool get hasPendingWrites => _pendingWriteCount > 0;

  /// Pre-warms the background worker isolate without blocking the caller.
  void start() {
    if (_closed || _workerPort != null) return;
    unawaited(_ensurePort().then((_) {}, onError: (Object _) {}));
  }

  Future<SendPort> _ensurePort() {
    if (_closed) {
      return Future<SendPort>.error(
        StateError('StudioPersistenceWorker is closed'),
      );
    }
    final existing = _workerPort;
    if (existing != null) return existing.future;
    final portCompleter = Zone.root.run(Completer<SendPort>.new);
    _workerPort = portCompleter;
    final responses = Zone.root.run(ReceivePort.new);
    _responses = responses;
    Zone.root.run(() {
      responses.listen((dynamic raw) {
        if (raw is SendPort) {
          _readyPort = raw;
          if (_preStartQueue.isNotEmpty) {
            for (final queued in _preStartQueue) {
              raw.send(queued);
            }
            _preStartQueue.clear();
          }
          if (!portCompleter.isCompleted) portCompleter.complete(raw);
          return;
        }
        if (raw is! Map) return;
        final id = raw['id'] as int?;
        if (id == null) return;
        final completer = _pending.remove(id);
        if (completer == null || completer.isCompleted) return;
        if (raw['ok'] == true) {
          completer.complete(raw['result']);
        } else {
          completer.completeError(_decodeError(raw));
        }
      });
      unawaited(
        Isolate.spawn(
          _persistenceWorkerMain,
          responses.sendPort,
          debugName: 'StudioPersistenceWorker',
        ).then(
          (isolate) {
            _isolate = isolate;
          },
          onError: (Object err, StackTrace st) {
            responses.close();
            _responses = null;
            _workerPort = null;
            _readyPort = null;
            _preStartQueue.clear();
            for (final c in _pending.values) {
              if (!c.isCompleted) c.completeError(err, st);
            }
            _pending.clear();
            if (!portCompleter.isCompleted) {
              portCompleter.completeError(err, st);
            }
          },
        ),
      );
    });
    return portCompleter.future;
  }

  Object _decodeError(Map<dynamic, dynamic> raw) {
    final kind = raw['errorType'] as String?;
    final message = raw['message'] as String? ?? 'Unknown persistence error';
    switch (kind) {
      case 'format':
        return FormatException(message);
      case 'fs':
        final path = raw['path'] as String?;
        final osMsg = raw['osError'] as String?;
        final osCode = raw['errorCode'] as int?;
        return FileSystemException(
          message,
          path ?? '',
          osMsg != null ? OSError(osMsg, osCode ?? 0) : null,
        );
      default:
        return StateError(message);
    }
  }

  Future<Object?> _send(Map<String, Object?> payload, {bool isWrite = false}) {
    if (_closed) {
      return Future<Object?>.error(
        StateError('StudioPersistenceWorker is closed'),
      );
    }
    if (isWrite) _pendingWriteCount++;
    final id = ++_nextId;
    final completer = Completer<Object?>();
    _pending[id] = completer;
    final msg = <String, Object?>{...payload, 'id': id};
    final ready = _readyPort;
    if (ready != null) {
      ready.send(msg);
    } else {
      _preStartQueue.add(msg);
      unawaited(_ensurePort().then((_) {}, onError: (Object _) {}));
    }
    return completer.future.whenComplete(() {
      if (isWrite) _pendingWriteCount--;
    });
  }

  /// Enqueues an atomic draft write. Returns `true` if written to disk or
  /// `false` if skipped because a newer sequence number superseded it.
  Future<bool> writeDraft(
    File file,
    Json json, {
    required int seq,
    Directory? recoveryHome,
    bool private = true,
  }) async {
    final res = await _send({
      'op': 'writeDraft',
      'path': file.path,
      'json': json,
      'seq': seq,
      'private': private,
      if (recoveryHome != null) 'recoveryHome': recoveryHome.path,
    }, isWrite: true);
    return res == true;
  }

  /// Enqueues an explicit snapshot write in strict FIFO order (never skipped).
  Future<void> writeSnapshot(
    File file,
    Json json, {
    Directory? recoveryHome,
    bool private = true,
  }) async {
    await _send({
      'op': 'writeSnapshot',
      'path': file.path,
      'json': json,
      'private': private,
      if (recoveryHome != null) 'recoveryHome': recoveryHome.path,
    }, isWrite: true);
  }

  /// Enqueues an explicit JSON file write in strict FIFO order (never skipped).
  /// When [expected] is provided, verifies the destination still matches before
  /// renaming and returns the exact written [DesignFileRevision].
  Future<DesignFileRevision> writeJson(
    File file,
    Json json, {
    DesignFileRevision? expected,
  }) async {
    final res = await _send({
      'op': 'writeJson',
      'path': file.path,
      'json': json,
      if (expected != null)
        'expected': TransferableTypedData.fromList([expected._bytes]),
    }, isWrite: true);
    final data = res! as TransferableTypedData;
    return DesignFileRevision(data.materialize().asUint8List());
  }

  /// Checks whether [file] on disk still matches [expected] off the UI isolate.
  Future<bool> matchesRevision(File file, DesignFileRevision expected) async {
    final res = await _send({
      'op': 'matchesRevision',
      'path': file.path,
      'expected': TransferableTypedData.fromList([expected._bytes]),
    });
    return res == true;
  }

  /// Enqueues an explicit UTF-8 string file write in strict FIFO order.
  Future<void> writeString(File file, String text) async {
    await _send({
      'op': 'writeString',
      'path': file.path,
      'text': text,
    }, isWrite: true);
  }

  /// Enqueues an explicit binary file write using `TransferableTypedData`.
  Future<void> writeBytes(File file, Uint8List bytes) async {
    await _send({
      'op': 'writeBytes',
      'path': file.path,
      'data': TransferableTypedData.fromList([bytes]),
    }, isWrite: true);
  }

  /// Reads and JSON-decodes a design file on the worker isolate while enforcing
  /// the 40 MB size cap. Returns `null` if [allowMissing] is true and the file
  /// does not exist.
  Future<Object?> readDesignJson(File file, {bool allowMissing = false}) {
    return _send({
      'op': 'readDesign',
      'path': file.path,
      'maxBytes': maxDesignBytes,
      'allowMissing': allowMissing,
    });
  }

  /// Reads, JSON-decodes, and validates a design file on the worker isolate
  /// while enforcing the 40 MB size cap. Returns `null` if [allowMissing] is
  /// true and the file does not exist.
  Future<Design?> readDesign(File file, {bool allowMissing = false}) async {
    final result = await _send({
      'op': 'readDesignParsed',
      'path': file.path,
      'maxBytes': maxDesignBytes,
      'allowMissing': allowMissing,
    });
    if (result == null && allowMissing) return null;
    return result! as Design;
  }

  /// Reads, JSON-decodes, and validates a design file on the worker isolate
  /// while enforcing the 40 MB size cap, returning both the parsed [Design]
  /// and its exact on-disk [DesignFileRevision].
  Future<({Design design, DesignFileRevision revision})> readDesignWithRevision(
    File file,
  ) async {
    final raw = await _send({
      'op': 'readDesignWithRevision',
      'path': file.path,
    });
    final map = (raw! as Map).cast<String, Object?>();
    final design = map['design']! as Design;
    final bytes = (map['bytes']! as TransferableTypedData)
        .materialize()
        .asUint8List();
    return (design: design, revision: DesignFileRevision(bytes));
  }

  /// Copies [source] to [destinationPath] on the worker isolate.
  Future<void> copyFile(File source, String destinationPath) async {
    await _send({
      'op': 'copyFile',
      'source': source.path,
      'destination': destinationPath,
    }, isWrite: true);
  }

  /// Lists `.aether` snapshot files in [dir] sorted descending by path.
  /// When [recoveryHome] is provided, verifies both [recoveryHome] and [dir]
  /// are owned Studio directories and lists entries without following symlinks.
  Future<List<File>> listSnapshots(
    Directory dir, {
    Directory? recoveryHome,
  }) async {
    final raw = await _send({
      'op': 'listSnapshots',
      'dirPath': dir.path,
      if (recoveryHome != null) 'recoveryHome': recoveryHome.path,
    });
    return [for (final p in (raw! as List).cast<String>()) File(p)];
  }

  /// Waits until all previously enqueued operations have completed in order.
  Future<void> flush() async {
    if (_closing != null) {
      await _closing;
      return;
    }
    if (_workerPort == null) return;
    await _send({'op': 'flush'});
  }

  /// Drains all previously enqueued operations, shuts down the worker isolate,
  /// and closes the response port.
  Future<void> close() {
    if (_closing != null) return _closing!;
    _closed = true;
    final completer = Zone.root.run(Completer<void>.new);
    _closing = completer.future;
    Zone.root.run(() => unawaited(_shutdown(completer)));
    return _closing!;
  }

  Future<void> _shutdown(Completer<void> done) async {
    try {
      final portCompleter = _workerPort;
      if (portCompleter != null) {
        final id = ++_nextId;
        final ack = Zone.root.run(Completer<Object?>.new);
        _pending[id] = ack;
        final msg = <String, Object?>{'op': 'close', 'id': id};
        final ready = _readyPort;
        if (ready != null) {
          ready.send(msg);
        } else {
          _preStartQueue.add(msg);
          await portCompleter.future;
        }
        await ack.future;
      }
    } catch (_) {
      // Best-effort shutdown.
    } finally {
      for (final c in _pending.values) {
        if (!c.isCompleted) {
          c.completeError(StateError('StudioPersistenceWorker closed'));
        }
      }
      _pending.clear();
      _preStartQueue.clear();
      _readyPort = null;
      _responses?.close();
      _responses = null;
      _isolate?.kill(priority: Isolate.beforeNextEvent);
      _isolate = null;
      if (!done.isCompleted) done.complete();
    }
  }
}

void _persistenceWorkerMain(SendPort replyPort) {
  final inbox = ReceivePort();
  final queue = Queue<Map<String, Object?>>();
  final latestDraftSeq = <String, int>{};
  var draining = false;

  Future<void> drain() async {
    if (draining) return;
    draining = true;
    try {
      while (queue.isNotEmpty) {
        // Yield one event-loop turn so any draft messages that arrived while
        // the previous disk write ran are ingested and update latestDraftSeq.
        await Future<void>.delayed(Duration.zero);
        if (queue.isEmpty) break;
        final msg = queue.removeFirst();
        final shouldClose = _handleWorkerMessage(
          msg,
          latestDraftSeq,
          replyPort,
          inbox,
        );
        if (shouldClose) {
          queue.clear();
          return;
        }
      }
    } finally {
      draining = false;
    }
  }

  inbox.listen((dynamic raw) {
    if (raw is! Map) return;
    final msg = raw.cast<String, Object?>();
    if (msg['op'] == 'writeDraft') {
      final path = msg['path']! as String;
      final seq = msg['seq']! as int;
      final prev = latestDraftSeq[path];
      if (prev == null || seq > prev) {
        latestDraftSeq[path] = seq;
      }
    }
    queue.addLast(msg);
    unawaited(drain());
  });

  replyPort.send(inbox.sendPort);
}

bool _handleWorkerMessage(
  Map<String, Object?> msg,
  Map<String, int> latestDraftSeq,
  SendPort replyPort,
  ReceivePort inbox,
) {
  final id = msg['id']! as int;
  final op = msg['op']! as String;
  try {
    switch (op) {
      case 'writeDraft':
        final path = msg['path']! as String;
        final seq = msg['seq']! as int;
        final latest = latestDraftSeq[path];
        if (latest != null && seq < latest) {
          replyPort.send(<String, Object?>{
            'id': id,
            'ok': true,
            'result': false,
          });
          return false;
        }
        final recoveryHome = msg['recoveryHome'] as String?;
        if (recoveryHome != null &&
            !isOwnedStudioDirectory(Directory(recoveryHome))) {
          throw FileSystemException('恢复目录不可用', recoveryHome);
        }
        final bytes = utf8.encode(jsonEncode(msg['json']));
        atomicWrite(File(path), bytes, private: msg['private'] == true);
        replyPort.send(<String, Object?>{'id': id, 'ok': true, 'result': true});
        return false;
      case 'writeSnapshot':
        final path = msg['path']! as String;
        final recoveryHome = msg['recoveryHome'] as String?;
        if (recoveryHome != null &&
            !isOwnedStudioDirectory(Directory(recoveryHome))) {
          throw FileSystemException('恢复目录不可用', recoveryHome);
        }
        final bytes = utf8.encode(jsonEncode(msg['json']));
        atomicWrite(File(path), bytes, private: msg['private'] == true);
        replyPort.send(<String, Object?>{'id': id, 'ok': true, 'result': null});
        return false;
      case 'writeJson':
        final path = msg['path']! as String;
        final expectedData = msg['expected'] as TransferableTypedData?;
        final expected = expectedData == null
            ? null
            : DesignFileRevision(expectedData.materialize().asUint8List());
        final bytes = utf8.encode(jsonEncode(msg['json']));
        atomicWrite(File(path), bytes, expected: expected);
        replyPort.send(<String, Object?>{
          'id': id,
          'ok': true,
          'result': TransferableTypedData.fromList([Uint8List.fromList(bytes)]),
        });
        return false;
      case 'matchesRevision':
        final path = msg['path']! as String;
        final expectedData = msg['expected']! as TransferableTypedData;
        final expected = DesignFileRevision(
          expectedData.materialize().asUint8List(),
        );
        replyPort.send(<String, Object?>{
          'id': id,
          'ok': true,
          'result': expected.matches(File(path)),
        });
        return false;
      case 'writeString':
        final path = msg['path']! as String;
        final text = msg['text']! as String;
        atomicWrite(File(path), utf8.encode(text));
        replyPort.send(<String, Object?>{'id': id, 'ok': true, 'result': null});
        return false;
      case 'writeBytes':
        final path = msg['path']! as String;
        final data = msg['data']! as TransferableTypedData;
        final bytes = data.materialize().asUint8List();
        atomicWrite(File(path), bytes);
        replyPort.send(<String, Object?>{'id': id, 'ok': true, 'result': null});
        return false;
      case 'readDesign':
      case 'readDesignParsed':
        final path = msg['path']! as String;
        final maxBytes = msg['maxBytes']! as int;
        final allowMissing = msg['allowMissing'] == true;
        final file = File(path);
        if (allowMissing && !file.existsSync()) {
          replyPort.send(<String, Object?>{
            'id': id,
            'ok': true,
            'result': null,
          });
          return false;
        }
        if (file.lengthSync() > maxBytes) {
          throw const FormatException('文件超过 40 MB');
        }
        final decoded = jsonDecode(file.readAsStringSync());
        final result = op == 'readDesignParsed'
            ? Design.parse(decoded)
            : decoded;
        replyPort.send(<String, Object?>{
          'id': id,
          'ok': true,
          'result': result,
        });
        return false;
      case 'readDesignWithRevision':
        final path = msg['path']! as String;
        final revision = DesignFileRevision.read(File(path));
        final design = revision.decode();
        replyPort.send(<String, Object?>{
          'id': id,
          'ok': true,
          'result': <String, Object?>{
            'design': design,
            'bytes': TransferableTypedData.fromList([revision._bytes]),
          },
        });
        return false;
      case 'copyFile':
        final source = msg['source']! as String;
        final destination = msg['destination']! as String;
        File(source).copySync(destination);
        replyPort.send(<String, Object?>{'id': id, 'ok': true, 'result': null});
        return false;
      case 'listSnapshots':
        final dir = Directory(msg['dirPath']! as String);
        final recoveryHome = msg['recoveryHome'] as String?;
        if ((recoveryHome != null &&
                !isOwnedStudioDirectory(Directory(recoveryHome))) ||
            !isOwnedStudioDirectory(dir)) {
          replyPort.send(<String, Object?>{
            'id': id,
            'ok': true,
            'result': <String>[],
          });
          return false;
        }
        final paths =
            dir
                .listSync(followLinks: false)
                .whereType<File>()
                .where((f) => f.path.endsWith('.aether'))
                .map((f) => f.path)
                .toList()
              ..sort((a, b) => b.compareTo(a));
        replyPort.send(<String, Object?>{
          'id': id,
          'ok': true,
          'result': paths,
        });
        return false;
      case 'flush':
        replyPort.send(<String, Object?>{'id': id, 'ok': true, 'result': null});
        return false;
      case 'close':
        inbox.close();
        replyPort.send(<String, Object?>{'id': id, 'ok': true, 'result': null});
        return true;
      default:
        throw StateError('Unknown persistence operation: $op');
    }
  } on FormatException catch (e) {
    replyPort.send(<String, Object?>{
      'id': id,
      'ok': false,
      'errorType': 'format',
      'message': e.message,
    });
    return false;
  } on FileSystemException catch (e) {
    replyPort.send(<String, Object?>{
      'id': id,
      'ok': false,
      'errorType': 'fs',
      'message': e.message,
      'path': e.path,
      'osError': e.osError?.message,
      'errorCode': e.osError?.errorCode,
    });
    return false;
  } catch (e) {
    replyPort.send(<String, Object?>{
      'id': id,
      'ok': false,
      'errorType': 'error',
      'message': e.toString(),
    });
    return false;
  }
}
