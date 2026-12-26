import 'dart:io';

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

void atomicWrite(File file, List<int> bytes) {
  if (!file.parent.existsSync()) file.parent.createSync(recursive: true);
  final temp = File('${file.path}.$pid.${uid()}.tmp');
  try {
    temp.writeAsBytesSync(bytes, flush: true);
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
