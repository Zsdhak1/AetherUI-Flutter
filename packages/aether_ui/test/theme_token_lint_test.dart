import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Directories guarded against raw hardcoded color literals.
const _guardedDirs = [
  'lib/src/controls',
  'lib/src/navigation',
  'lib/src/pickers',
  'lib/src/data',
];

final _rawColorPattern = RegExp(
  r'\bColor\s*\(\s*0x[0-9a-fA-F]+\s*,?\s*\)|\bColors\.[a-zA-Z0-9_]+',
);

/// Documented narrow allowlist for intentional non-theme literals (color-math,
/// default swatch presets, compositing masks, and pre-existing out-of-scope
/// constants). Each entry maps a package-relative file path to the exact set of
/// normalized literal tokens allowed in that file, along with a rationale.
const _allowlist = <String, ({Set<String> literals, String reason})>{
  'lib/src/pickers/color.dart': (
    literals: {
      // Default preset swatches in AetherColorPicker.defaultSwatches
      'Color(0xff2563eb)',
      'Color(0xff6846db)',
      'Color(0xffc72a87)',
      'Color(0xffe34941)',
      'Color(0xffef9321)',
      'Color(0xff138860)',
      'Color(0xff172133)',
      'Color(0xffffffff)',
      // HSV saturation-value spectrum gradient endpoints in _Plane
      'Colors.white',
      'Colors.black',
    },
    reason: 'Default swatch presets and HSV spectrum color-math endpoints',
  ),
  'lib/src/controls/slider.dart': (
    literals: {'Colors.white'},
    reason: 'Canvas.saveLayer alpha compositing mask requires white RGB',
  ),
  'lib/src/controls/progress.dart': (
    literals: {'Color(0x00FFFFFF)', 'Color(0x5CFFFFFF)'},
    reason: 'Pre-existing progress shimmer sheen stops (out of audit scope)',
  ),
  'lib/src/navigation/destinations.dart': (
    literals: {'Color(0xFFFFFFFF)'},
    reason: 'Unprimed AetherTimedColor placeholder snapped before first paint',
  ),
  'lib/src/navigation/workspace.dart': (
    literals: {'Colors.white'},
    reason: 'Pre-existing workspace footer dark tint (out of audit scope)',
  ),
};

String _normalizeLiteral(String raw) =>
    raw.replaceAll(RegExp(r'\s+'), '').replaceAll(',)', ')');

bool _isAlwaysAllowed(String normalized) =>
    normalized == 'Colors.transparent' ||
    normalized.toLowerCase() == 'color(0x00000000)';

/// Scans [source] for disallowed raw `Color(0x...)` and `Colors.*` literals.
List<String> findDisallowedColorLiterals(
  String source, {
  required String relativePath,
}) {
  final normalizedPath = relativePath.replaceAll('\\', '/');
  final allowedForFile = _allowlist[normalizedPath]?.literals ?? const {};
  final violations = <String>[];

  // Strip single-line and block comments so doc comments are not flagged.
  final stripped = source
      .replaceAllMapped(
        RegExp(r'/\*[\s\S]*?\*/'),
        (m) => '\n' * ('\n'.allMatches(m.group(0)!).length),
      )
      .replaceAll(RegExp(r'//[^\n]*'), '');

  for (final match in _rawColorPattern.allMatches(stripped)) {
    final normalized = _normalizeLiteral(match.group(0)!);
    if (_isAlwaysAllowed(normalized)) continue;
    if (allowedForFile.contains(normalized)) continue;
    final line = '\n'.allMatches(stripped.substring(0, match.start)).length + 1;
    violations.add(
      '$normalizedPath:$line: disallowed raw color literal `$normalized`. '
      'Use AetherColorPalette (AetherTheme.colorsOf(context)) or '
      'AetherStateLayer instead.',
    );
  }
  return violations;
}

Directory _resolvePackageRoot() {
  final cwd = Directory.current;
  if (File('${cwd.path}/pubspec.yaml').existsSync() &&
      Directory('${cwd.path}/lib/src/controls').existsSync()) {
    return cwd;
  }
  final nested = Directory('${cwd.path}/packages/aether_ui');
  if (nested.existsSync()) return nested;
  throw StateError('Could not locate packages/aether_ui root from ${cwd.path}');
}

void main() {
  group('Theme token static color-literal guardrail', () {
    test(
      'guarded source directories contain no disallowed raw color literals',
      () {
        final root = _resolvePackageRoot();
        final violations = <String>[];

        for (final dirPath in _guardedDirs) {
          final dir = Directory('${root.path}/$dirPath');
          expect(
            dir.existsSync(),
            isTrue,
            reason: 'Expected guarded directory $dirPath to exist',
          );
          final files =
              dir
                  .listSync(recursive: true)
                  .whereType<File>()
                  .where((f) => f.path.endsWith('.dart'))
                  .toList()
                ..sort((a, b) => a.path.compareTo(b.path));

          for (final file in files) {
            final rel = file.path
                .substring(root.path.length + 1)
                .replaceAll('\\', '/');
            violations.addAll(
              findDisallowedColorLiterals(
                file.readAsStringSync(),
                relativePath: rel,
              ),
            );
          }
        }

        expect(
          violations,
          isEmpty,
          reason:
              'Found disallowed raw color literals:\n${violations.join('\n')}',
        );
      },
    );

    test('flags newly introduced Color(0x...) and Colors.* literals', () {
      const sample = '''
final a = const Color(0xFF112233);
final b = Colors.white;
final c = Colors.black;
final d = Color(
  0x40FFFFFF,
);
final ok = Colors.transparent;
final okZero = const Color(0x00000000);
// Colors.red in a comment should be ignored
''';
      final violations = findDisallowedColorLiterals(
        sample,
        relativePath: 'lib/src/controls/segmented_control.dart',
      );
      expect(violations, hasLength(4));
      expect(violations[0], contains('Color(0xFF112233)'));
      expect(violations[0], contains('AetherColorPalette'));
      expect(violations[1], contains('Colors.white'));
      expect(violations[2], contains('Colors.black'));
      expect(violations[3], contains('Color(0x40FFFFFF)'));
    });

    test('respects documented allowlist entries', () {
      const sample = '''
const swatch = Color(0xff2563eb);
const bad = Color(0xff123456);
''';
      final violations = findDisallowedColorLiterals(
        sample,
        relativePath: 'lib/src/pickers/color.dart',
      );
      expect(violations, hasLength(1));
      expect(violations.single, contains('Color(0xff123456)'));
    });
  });
}
