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
/// constants). Each entry maps a package-relative file path to the exact
/// per-literal occurrence count allowed in that file, along with a rationale.
const _allowlist = <String, ({Map<String, int> literals, String reason})>{
  'lib/src/pickers/color.dart': (
    literals: {
      // Default preset swatches in AetherColorPicker.defaultSwatches
      'Color(0xff2563eb)': 1,
      'Color(0xff6846db)': 1,
      'Color(0xffc72a87)': 1,
      'Color(0xffe34941)': 1,
      'Color(0xffef9321)': 1,
      'Color(0xff138860)': 1,
      'Color(0xff172133)': 1,
      'Color(0xffffffff)': 1,
      // HSV saturation-value spectrum gradient endpoints in _Plane
      'Colors.white': 1,
      'Colors.black': 1,
    },
    reason: 'Default swatch presets and HSV spectrum color-math endpoints',
  ),
  'lib/src/controls/slider.dart': (
    literals: {'Colors.white': 1},
    reason: 'Canvas.saveLayer alpha compositing mask requires white RGB',
  ),
  'lib/src/controls/progress.dart': (
    literals: {'Color(0x00FFFFFF)': 4, 'Color(0x5CFFFFFF)': 2},
    reason: 'Pre-existing progress shimmer sheen stops (out of audit scope)',
  ),
  'lib/src/navigation/destinations.dart': (
    literals: {'Color(0xFFFFFFFF)': 1},
    reason: 'Unprimed AetherTimedColor placeholder snapped before first paint',
  ),
  'lib/src/navigation/workspace.dart': (
    literals: {'Colors.white': 1},
    reason: 'Pre-existing workspace footer dark tint (out of audit scope)',
  ),
};

String _normalizeLiteral(String raw) =>
    raw.replaceAll(RegExp(r'\s+'), '').replaceAll(',)', ')');

bool _isAlwaysAllowed(String normalized) =>
    normalized == 'Colors.transparent' ||
    normalized.toLowerCase() == 'color(0x00000000)';

bool _isIdentChar(int codeUnit) =>
    (codeUnit >= 0x30 && codeUnit <= 0x39) ||
    (codeUnit >= 0x41 && codeUnit <= 0x5A) ||
    (codeUnit >= 0x61 && codeUnit <= 0x7A) ||
    codeUnit == 0x5F ||
    codeUnit == 0x24;

/// Strips Dart line (`//...`) and nested block (`/*...*/`) comments while
/// leaving string literals (including ones containing `//`, `/*`, or `${...}`)
/// intact and preserving newlines for accurate line numbers.
String _stripComments(String source) {
  final out = StringBuffer();
  final len = source.length;
  // Stack of active string literal contexts inside `${...}` interpolations.
  final interpolationStrings = <({String quote, bool raw, int braceDepth})>[];
  var i = 0;

  while (i < len) {
    final ch = source.codeUnitAt(i);

    // Line comment
    if (ch == 0x2F && i + 1 < len && source.codeUnitAt(i + 1) == 0x2F) {
      i += 2;
      while (i < len && source.codeUnitAt(i) != 0x0A) {
        i++;
      }
      continue;
    }

    // Block comment (Dart supports nested /* ... */)
    if (ch == 0x2F && i + 1 < len && source.codeUnitAt(i + 1) == 0x2A) {
      i += 2;
      var depth = 1;
      while (i < len && depth > 0) {
        final cur = source.codeUnitAt(i);
        if (cur == 0x2F && i + 1 < len && source.codeUnitAt(i + 1) == 0x2A) {
          depth++;
          i += 2;
        } else if (cur == 0x2A &&
            i + 1 < len &&
            source.codeUnitAt(i + 1) == 0x2F) {
          depth--;
          i += 2;
        } else {
          if (cur == 0x0A) out.write('\n');
          i++;
        }
      }
      out.write(' ');
      continue;
    }

    // Track braces when inside a `${...}` string interpolation expression.
    if (interpolationStrings.isNotEmpty) {
      if (ch == 0x7B) {
        final top = interpolationStrings.removeLast();
        interpolationStrings.add((
          quote: top.quote,
          raw: top.raw,
          braceDepth: top.braceDepth + 1,
        ));
        out.write('{');
        i++;
        continue;
      }
      if (ch == 0x7D) {
        final top = interpolationStrings.removeLast();
        out.write('}');
        i++;
        if (top.braceDepth == 1) {
          i = _consumeStringBody(
            source,
            i,
            top.quote,
            top.raw,
            out,
            interpolationStrings,
          );
        } else {
          interpolationStrings.add((
            quote: top.quote,
            raw: top.raw,
            braceDepth: top.braceDepth - 1,
          ));
        }
        continue;
      }
    }

    // Raw string prefix `r'...'` / `r'''...'''` / `r"..."` / `r"""..."""`
    var raw = false;
    var quoteStart = i;
    if (ch == 0x72 &&
        (i == 0 || !_isIdentChar(source.codeUnitAt(i - 1))) &&
        i + 1 < len &&
        (source.codeUnitAt(i + 1) == 0x27 ||
            source.codeUnitAt(i + 1) == 0x22)) {
      raw = true;
      quoteStart = i + 1;
    }

    final q = source.codeUnitAt(quoteStart);
    if (q == 0x27 || q == 0x22) {
      final triple =
          quoteStart + 2 < len &&
          source.codeUnitAt(quoteStart + 1) == q &&
          source.codeUnitAt(quoteStart + 2) == q;
      final quote = String.fromCharCode(q) * (triple ? 3 : 1);
      if (raw) out.write('r');
      out.write(quote);
      i = _consumeStringBody(
        source,
        quoteStart + quote.length,
        quote,
        raw,
        out,
        interpolationStrings,
      );
      continue;
    }

    out.writeCharCode(ch);
    i++;
  }
  return out.toString();
}

int _consumeStringBody(
  String source,
  int start,
  String quote,
  bool raw,
  StringBuffer out,
  List<({String quote, bool raw, int braceDepth})> interpolationStrings,
) {
  final len = source.length;
  var i = start;
  while (i < len) {
    if (source.startsWith(quote, i)) {
      out.write(quote);
      return i + quote.length;
    }
    final ch = source.codeUnitAt(i);
    if (!raw && ch == 0x5C && i + 1 < len) {
      out.write(source.substring(i, i + 2));
      i += 2;
      continue;
    }
    if (!raw && ch == 0x24 && i + 1 < len && source.codeUnitAt(i + 1) == 0x7B) {
      out.write(r'${');
      interpolationStrings.add((quote: quote, raw: raw, braceDepth: 1));
      return i + 2;
    }
    out.writeCharCode(ch);
    i++;
  }
  return i;
}

/// Counts allowed literal occurrences encountered in [source].
Map<String, int> countDisallowedOrAllowedLiterals(String source) {
  final stripped = _stripComments(source);
  final counts = <String, int>{};
  for (final match in _rawColorPattern.allMatches(stripped)) {
    final normalized = _normalizeLiteral(match.group(0)!);
    if (_isAlwaysAllowed(normalized)) continue;
    counts[normalized] = (counts[normalized] ?? 0) + 1;
  }
  return counts;
}

/// Scans [source] for disallowed raw `Color(0x...)` and `Colors.*` literals,
/// enforcing exact per-file allowed occurrence counts from `_allowlist`.
List<String> findDisallowedColorLiterals(
  String source, {
  required String relativePath,
}) {
  final normalizedPath = relativePath.replaceAll('\\', '/');
  final allowedForFile = _allowlist[normalizedPath]?.literals ?? const {};
  final seen = <String, int>{};
  final violations = <String>[];
  final stripped = _stripComments(source);

  for (final match in _rawColorPattern.allMatches(stripped)) {
    final normalized = _normalizeLiteral(match.group(0)!);
    if (_isAlwaysAllowed(normalized)) continue;
    final allowedCount = allowedForFile[normalized] ?? 0;
    final nextCount = (seen[normalized] ?? 0) + 1;
    seen[normalized] = nextCount;
    if (nextCount <= allowedCount) continue;
    final line = '\n'.allMatches(stripped.substring(0, match.start)).length + 1;
    final suffix = allowedCount > 0
        ? ' (allowed count $allowedCount exceeded; occurrence #$nextCount)'
        : '';
    violations.add(
      '$normalizedPath:$line: disallowed raw color literal `$normalized`$suffix. '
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
    test('guarded source directories contain no disallowed raw color literals or stale allowlist entries', () {
      final root = _resolvePackageRoot();
      final violations = <String>[];
      final seenFiles = <String>{};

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
          seenFiles.add(rel);
          final source = file.readAsStringSync();
          violations.addAll(
            findDisallowedColorLiterals(source, relativePath: rel),
          );
          final allowEntry = _allowlist[rel];
          if (allowEntry != null) {
            final counts = countDisallowedOrAllowedLiterals(source);
            for (final entry in allowEntry.literals.entries) {
              final actual = counts[entry.key] ?? 0;
              if (actual < entry.value) {
                violations.add(
                  '$rel: stale allowlist entry for `${entry.key}` '
                  '(allowed ${entry.value}, found $actual). Tighten _allowlist.',
                );
              }
            }
          }
        }
      }

      for (final path in _allowlist.keys) {
        if (!seenFiles.contains(path)) {
          violations.add('$path: allowlist entry does not match any file.');
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found disallowed raw color literals or stale allowlist entries:\n'
            '${violations.join('\n')}',
      );
    });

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
/* Colors.blue /* nested Colors.green */ Colors.yellow */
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

    test(
      'strips comments without corrupting string literals containing //',
      () {
        const sample = r'''
const url = 'https://example.com'; final bad1 = Colors.red; // Colors.amber
const rawUrl = r'http://foo.bar/baz'; final bad2 = Colors.purple;
const openBlock = '/*'; final bad3 = Colors.orange; const closeBlock = '*/';
const interp = '${'https://x.y'}'; final bad4 = Colors.teal;
''';
        final violations = findDisallowedColorLiterals(
          sample,
          relativePath: 'lib/src/controls/buttons.dart',
        );
        expect(violations, hasLength(4));
        expect(violations[0], contains('Colors.red'));
        expect(violations[1], contains('Colors.purple'));
        expect(violations[2], contains('Colors.orange'));
        expect(violations[3], contains('Colors.teal'));
      },
    );

    test('enforces exact per-file allowlist counts', () {
      const colorSample = '''
const swatch = Color(0xff2563eb);
const allowedWhite = Colors.white;
const extraWhite = Colors.white;
const allowedBlack = Colors.black;
const extraBlack = Colors.black;
const bad = Color(0xff123456);
''';
      final colorViolations = findDisallowedColorLiterals(
        colorSample,
        relativePath: 'lib/src/pickers/color.dart',
      );
      expect(colorViolations, hasLength(3));
      expect(colorViolations[0], contains('Colors.white'));
      expect(colorViolations[0], contains('occurrence #2'));
      expect(colorViolations[1], contains('Colors.black'));
      expect(colorViolations[1], contains('occurrence #2'));
      expect(colorViolations[2], contains('Color(0xff123456)'));

      const sliderSample = '''
const mask = Colors.white;
const regression = Colors.white;
''';
      final sliderViolations = findDisallowedColorLiterals(
        sliderSample,
        relativePath: 'lib/src/controls/slider.dart',
      );
      expect(sliderViolations, hasLength(1));
      expect(sliderViolations.single, contains('Colors.white'));

      const workspaceSample = '''
const footer = Colors.white;
const regression = Colors.white;
''';
      final workspaceViolations = findDisallowedColorLiterals(
        workspaceSample,
        relativePath: 'lib/src/navigation/workspace.dart',
      );
      expect(workspaceViolations, hasLength(1));
      expect(workspaceViolations.single, contains('Colors.white'));
    });
  });
}
