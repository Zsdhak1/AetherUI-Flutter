import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:aether_designer/aether_designer.dart';

/// Keep these roots in sync with tools/aether_mcp/studio.mjs. Never put the
/// session key beside a design, in the source tree or beside the executable.
List<Directory> studioRoots({Map<String, String>? environment, String? temp}) {
  final env = environment ?? Platform.environment;
  final seen = <String>{};
  final result = <Directory>[];
  for (final root in [
    env['LOCALAPPDATA'],
    env['APPDATA'],
    temp ?? Directory.systemTemp.path,
  ]) {
    if (root == null || root.trim().isEmpty) continue;
    final dir = Directory(
      '${Directory(root).absolute.path}${Platform.pathSeparator}AetherStudio',
    );
    if (seen.add(dir.path.toLowerCase())) result.add(dir);
  }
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

void atomicWrite(File file, List<int> bytes, {DesignFileRevision? expected}) {
  if (!file.parent.existsSync()) file.parent.createSync(recursive: true);
  final temp = File('${file.path}.$pid.${uid()}.tmp');
  try {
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
      final draft = File('${dir.path}/draft.aether');
      if (!draft.existsSync()) continue;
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
