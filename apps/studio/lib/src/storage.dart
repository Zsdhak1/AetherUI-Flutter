import 'dart:io';

import 'package:aether_designer/aether_designer.dart';

bool get _isPosix => !Platform.isWindows;

int? _cachedPosixUid;

int? _currentPosixUid() {
  if (!_isPosix) return null;
  if (_cachedPosixUid != null) return _cachedPosixUid;
  final result = Process.runSync('id', ['-u']);
  if (result.exitCode != 0) return null;
  _cachedPosixUid = int.tryParse((result.stdout as String).trim());
  return _cachedPosixUid;
}

int? _ownerPosixUid(String path) {
  if (!_isPosix) return null;
  final args = Platform.isMacOS ? ['-f', '%u', path] : ['-c', '%u', path];
  final result = Process.runSync('stat', args);
  if (result.exitCode != 0) return null;
  return int.tryParse((result.stdout as String).trim());
}

void _chmodPosix(String path, String mode) {
  if (!_isPosix) return;
  final result = Process.runSync('chmod', [mode, path]);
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
  while (path.length > 1 && (path.endsWith('/') || path.endsWith(r'\'))) {
    path = path.substring(0, path.length - 1);
  }
  if (path == sep) return '$sep${segments.join(sep)}';
  return [path, ...segments].join(sep);
}

bool _isSafeExistingDirectory(Directory dir) {
  if (FileSystemEntity.typeSync(dir.path, followLinks: false) !=
      FileSystemEntityType.directory) {
    return false;
  }
  if (!_isPosix) return true;
  final currentUid = _currentPosixUid();
  final ownerUid = _ownerPosixUid(dir.path);
  return currentUid != null && ownerUid != null && ownerUid == currentUid;
}

void _ensurePrivateDirectory(Directory dir) {
  final type = FileSystemEntity.typeSync(dir.path, followLinks: false);
  if (type == FileSystemEntityType.link) {
    throw FileSystemException('Refusing to use symlinked directory', dir.path);
  }
  if (type == FileSystemEntityType.notFound) {
    if (_isPosix) {
      final parent = dir.parent;
      if (parent.path != dir.path && !parent.existsSync()) {
        parent.createSync(recursive: true);
      }
      final result = Process.runSync('mkdir', ['-m', '700', dir.path]);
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
  } else if (type != FileSystemEntityType.directory) {
    throw FileSystemException('Path is not a directory', dir.path);
  }

  if (_isPosix) {
    if (FileSystemEntity.typeSync(dir.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw FileSystemException(
        'Refusing to use non-directory or symlink',
        dir.path,
      );
    }
    final currentUid = _currentPosixUid();
    final ownerUid = _ownerPosixUid(dir.path);
    if (currentUid == null || ownerUid == null || ownerUid != currentUid) {
      throw FileSystemException(
        'Directory is not owned by current user',
        dir.path,
      );
    }
    final stat = dir.statSync();
    if ((stat.mode & 0x3f) != 0) {
      _chmodPosix(dir.path, '700');
    }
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
  final effectiveUid = uid ?? (isPosix ? _currentPosixUid() : null);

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

void atomicWrite(File file, List<int> bytes) {
  _ensurePrivateDirectory(file.parent);
  if (FileSystemEntity.typeSync(file.path, followLinks: false) ==
      FileSystemEntityType.link) {
    throw FileSystemException('Refusing to overwrite symlink', file.path);
  }
  final temp = File('${file.path}.$pid.${uid()}.tmp');
  try {
    temp.createSync(exclusive: true);
    if (_isPosix) {
      _chmodPosix(temp.path, '600');
    }
    temp.writeAsBytesSync(bytes, flush: true);
    temp.renameSync(file.path);
  } finally {
    if (FileSystemEntity.typeSync(temp.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      temp.deleteSync();
    }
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
      if (!_isSafeExistingDirectory(dir)) continue;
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
      atomicWrite(probe, [1]);
      probe.deleteSync();
      return dir;
    } on FileSystemException {
      continue;
    }
  }
  // The editor can still work in memory and save to a manually selected file.
  return roots.first;
}
