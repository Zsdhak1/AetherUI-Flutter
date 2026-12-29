import 'dart:convert';
import 'dart:io';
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
