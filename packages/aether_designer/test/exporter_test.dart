import 'dart:convert';
import 'dart:io';

import 'package:aether_designer/aether_designer.dart';
import 'package:flutter_test/flutter_test.dart';

// Minimal valid 1x1 transparent PNG encoded as base64.
const _samplePngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

void main() {
  group('DartWidgetExporter', () {
    test('Editor.exportDart defaults to widgetTree without aether_designer imports', () {
      final submit = Layer(
        'button',
        props: {
          'name': 'Submit',
          'x': 24,
          'y': 24,
          'text': 'Submit',
          'icon': 'check',
        },
      );
      final notifications = Layer(
        'switch',
        props: {
          'name': 'Notifications',
          'x': 24,
          'y': 96,
          'text': 'Enable notifications',
          'checked': true,
        },
      );
      final editor = Editor(
        Design(
          seed: '#1A73E8',
          dark: true,
          pages: [
            Sheet('Settings', layers: [submit, notifications]),
          ],
        ),
      );

      final code = editor.exportDart();

      expect(code, contains("import 'package:aether_ui/aether_ui.dart';"));
      expect(code, contains("import 'package:flutter/widgets.dart';"));
      expect(code, isNot(contains('package:aether_designer')));
      expect(code, isNot(contains('DesignPlayer')));
      expect(code, isNot(contains('Design.parse')));
      expect(code, contains('class StudioPage extends StatelessWidget'));
      expect(code, contains('final VoidCallback? onSubmitTap;'));
      expect(code, contains('final bool notificationsValue;'));
      expect(
        code,
        contains('final ValueChanged<bool>? onNotificationsChanged;'),
      );
      expect(code, contains('seedColor: const Color(0xFF1A73E8)'));
      expect(code, contains('brightness: Brightness.dark'));
      expect(code, contains('AetherTheme.maybeOf(context)'));
    });

    test(
      'ExportMode.prototypePlayer preserves legacy DesignPlayer wrapper',
      () {
        final editor = Editor(
          Design(
            pages: [
              Sheet('Home', layers: [Layer('button')]),
            ],
          ),
        );

        final legacy = editor.exportDart(mode: ExportMode.prototypePlayer);

        expect(
          legacy,
          contains("import 'package:aether_designer/aether_designer.dart';"),
        );
        expect(legacy, contains('Design.parse(jsonDecode('));
        expect(legacy, contains('DesignPlayer('));
        expect(legacy, contains("initialPage: '${editor.page.id}'"));
      },
    );

    test('Lowers row and column FlowLayout groups with member order, gap, and crossAxisAlignment', () {
      final a = Layer(
        'button',
        id: 'btn_a',
        group: 'row_group',
        props: {'name': 'First', 'x': 200, 'y': 40, 'text': 'First'},
      );
      final b = Layer(
        'button',
        id: 'btn_b',
        group: 'row_group',
        props: {'name': 'Second', 'x': 40, 'y': 40, 'text': 'Second'},
      );
      final c = Layer(
        'text',
        id: 'txt_c',
        group: 'col_group',
        props: {'name': 'Title', 'x': 40, 'y': 140, 'text': 'Heading'},
      );
      final d = Layer(
        'text',
        id: 'txt_d',
        group: 'col_group',
        props: {'name': 'Subtitle', 'x': 40, 'y': 200, 'text': 'Body'},
      );
      final hiddenInFlow = Layer(
        'badge',
        id: 'badge_hidden',
        group: 'col_group',
        props: {'name': 'Hidden Badge', 'hidden': true},
      );
      final page = Sheet(
        'Flows',
        layers: [a, b, c, d, hiddenInFlow],
        flows: {
          // Deliberately reversed order from paint order [a, b] -> [b, a].
          'row_group': FlowLayout(
            axis: 'row',
            gap: 16,
            cross: 'center',
            members: ['btn_b', 'btn_a'],
          ),
          'col_group': FlowLayout(
            axis: 'column',
            gap: 12,
            cross: 'end',
            members: ['txt_c', 'badge_hidden', 'txt_d'],
          ),
        },
      );
      final design = Design(pages: [page]);

      final code = const DartWidgetExporter().exportPage(design, page);

      expect(code, contains('Row('));
      expect(code, contains('crossAxisAlignment: CrossAxisAlignment.center'));
      expect(code, contains('const SizedBox(width: 16)'));
      // Verify btn_b ('Second') appears before btn_a ('First') in Row.
      expect(
        code.indexOf("label: 'Second'"),
        lessThan(code.indexOf("label: 'First'")),
      );

      expect(code, contains('Column('));
      expect(code, contains('crossAxisAlignment: CrossAxisAlignment.end'));
      expect(code, contains('const SizedBox(height: 12)'));
      expect(code, contains('// Hidden layer: Hidden Badge (badge)'));
      // Only one vertical gap between txt_c and txt_d (hidden layer skipped).
      expect(
        RegExp(r'const SizedBox\(height: 12\)').allMatches(code).length,
        1,
      );
    });

    test(
      'Emits responsive LayoutBuilder + Stack matching anchored() rules',
      () {
        final pinnedStart = Layer(
          'panel',
          props: {
            'name': 'Start',
            'x': 16,
            'y': 16,
            'w': 100,
            'h': 40,
            'anchorX': 'start',
            'anchorY': 'start',
          },
        );
        final centered = Layer(
          'panel',
          props: {
            'name': 'Center',
            'x': 200,
            'y': 100,
            'w': 120,
            'h': 60,
            'anchorX': 'center',
            'anchorY': 'center',
          },
        );
        final pinnedEnd = Layer(
          'panel',
          props: {
            'name': 'End',
            'x': 1100,
            'y': 640,
            'w': 140,
            'h': 48,
            'anchorX': 'end',
            'anchorY': 'end',
          },
        );
        final stretched = Layer(
          'panel',
          props: {
            'name': 'Stretch',
            'x': 32,
            'y': 80,
            'w': 1216,
            'h': 500,
            'anchorX': 'stretch',
            'anchorY': 'stretch',
          },
        );
        final page = Sheet(
          'Responsive',
          width: 1280,
          height: 720,
          layers: [pinnedStart, centered, pinnedEnd, stretched],
        );
        final code = const DartWidgetExporter().exportPage(
          Design(pages: [page]),
          page,
        );

        expect(code, contains("import 'dart:math' as math;"));
        expect(code, contains('LayoutBuilder('));
        expect(code, contains('final double dw = width - 1280;'));
        expect(code, contains('final double dh = height - 720;'));
        expect(code, contains('left: 200 + dw / 2,'));
        expect(code, contains('top: 100 + dh / 2,'));
        expect(code, contains('left: 1100 + dw,'));
        expect(code, contains('top: 640 + dh,'));
        expect(code, contains('width: math.max(4.0, 1216 + dw),'));
        expect(code, contains('height: math.max(4.0, 500 + dh),'));
      },
    );

    test(
      'Maps all 24 catalog types and exposes typed interactive parameters',
      () {
        final layers = <Layer>[];
        var y = 16.0;
        for (final type in catalog.keys) {
          final props = <String, Object?>{
            'name': 'Demo $type',
            'x': 16.0,
            'y': y,
            if (type == 'image') 'asset': _samplePngBase64,
          };
          layers.add(Layer(type, props: props));
          y += 80;
        }
        final page = Sheet(
          'AllComponents',
          width: 1280,
          height: 2400,
          layers: layers,
        );
        final code = const DartWidgetExporter().exportPage(
          Design(pages: [page]),
          page,
        );

        // Verify all 24 widget types are emitted.
        for (final expectedWidget in <String>[
          'Text(',
          'DecoratedBox(',
          'ClipOval(',
          'AetherIconButton(',
          'AetherFab(',
          'AetherComboBox<int>(',
          'AetherSpinBox(',
          'AetherTextArea(',
          'AetherBusyIndicator(',
          'AetherInlineAlert(',
          'AetherSkeleton(',
          'AetherIcon(',
          'Image(',
          'AetherDivider(',
          'AetherCard(',
          'AetherButton(',
          'AetherSwitch(',
          'AetherCheckBox(',
          'AetherSlider(',
          'AetherTextField(',
          'AetherSegmentedControl<int>(',
          'AetherProgressBar(',
          'AetherBadge(',
          'AetherTag(',
        ]) {
          expect(code, contains(expectedWidget), reason: expectedWidget);
        }

        // Verify typed constructor parameters for all interactive controls.
        expect(code, contains('final VoidCallback? onDemoButtonTap;'));
        expect(code, contains('final VoidCallback? onDemoIconButtonTap;'));
        expect(code, contains('final VoidCallback? onDemoFabTap;'));
        expect(code, contains('final VoidCallback? onDemoIconTap;'));
        expect(code, contains('final VoidCallback? onDemoTagTap;'));
        expect(
          code,
          contains('final ValueChanged<bool>? onDemoSwitchChanged;'),
        );
        expect(code, contains('final ValueChanged<bool>? onDemoCheckChanged;'));
        expect(
          code,
          contains('final ValueChanged<double>? onDemoSliderChanged;'),
        );
        expect(code, contains('final ValueChanged<int>? onDemoNumberChanged;'));
        expect(code, contains('final ValueChanged<int>? onDemoComboChanged;'));
        expect(
          code,
          contains('final ValueChanged<int>? onDemoSegmentsChanged;'),
        );
        expect(
          code,
          contains('final TextEditingController? demoInputController;'),
        );
        expect(
          code,
          contains('final ValueChanged<String>? onDemoInputChanged;'),
        );
        expect(
          code,
          contains('final AetherTextFieldController? demoTextareaController;'),
        );
        expect(
          code,
          contains('final ValueChanged<String>? onDemoTextareaChanged;'),
        );
        expect(code, contains('final ImageProvider? demoImageImage;'));
        expect(
          code,
          contains(
            'static final Uint8List _demoImageImageBytes = base64Decode(',
          ),
        );
      },
    );

    test('Sanitizes non-ASCII, spaces, digits, keywords, and duplicate names deterministically', () {
      expect(
        sanitizeCamelIdentifier('Save Changes', fallback: 'button'),
        'saveChanges',
      );
      expect(sanitizeCamelIdentifier('确认按钮', fallback: 'button'), 'button');
      expect(
        sanitizeCamelIdentifier('1st-Place!', fallback: 'button'),
        'item1stPlace',
      );
      expect(sanitizeCamelIdentifier('class', fallback: 'button'), 'classItem');
      expect(
        sanitizeCamelIdentifier('switch', fallback: 'toggle'),
        'switchItem',
      );

      final page = Sheet(
        'Sanitize',
        layers: [
          Layer('button', props: {'name': '确认'}),
          Layer('button', props: {'name': '确认'}),
          Layer('button', props: {'name': '1st Action!'}),
          Layer('switch', props: {'name': 'default'}),
          Layer('input', props: {'name': 'User Name'}),
          Layer('input', props: {'name': 'User Name'}),
        ],
      );
      final code = const DartWidgetExporter().exportPage(
        Design(pages: [page]),
        page,
      );

      expect(code, contains('final VoidCallback? onButtonTap;'));
      expect(code, contains('final VoidCallback? onButton2Tap;'));
      expect(code, contains('final VoidCallback? onItem1stActionTap;'));
      expect(code, contains('final bool defaultItemValue;'));
      expect(code, contains('final ValueChanged<bool>? onDefaultItemChanged;'));
      expect(
        code,
        contains('final TextEditingController? userNameController;'),
      );
      expect(
        code,
        contains('final TextEditingController? userName2Controller;'),
      );
    });

    test(
      'Emits comments for hidden layers and invalid base64 image payloads',
      () {
        final hiddenBtn = Layer(
          'button',
          props: {'name': 'Secret\nButton', 'hidden': true},
        );
        // Valid per Layer._isValidBase64 (non-multiple of 4), invalid for base64Decode.
        final brokenImg = Layer(
          'image',
          props: {'name': 'Corrupt Logo', 'asset': 'abc'},
        );
        final page = Sheet('EdgeCases', layers: [hiddenBtn, brokenImg]);
        final code = const DartWidgetExporter().exportPage(
          Design(pages: [page]),
          page,
        );

        expect(code, contains('// Hidden layer: Secret Button (button)'));
        expect(code, isNot(contains('onSecretButtonTap')));
        expect(
          code,
          contains(
            '// Unsupported or invalid image asset payload for Corrupt Logo',
          ),
        );
        expect(code, contains('final ImageProvider? corruptLogoImage;'));
        expect(code, isNot(contains('base64Decode(')));
      },
    );

    test('Multi-page export emits one StatelessWidget per page', () {
      final design = Design(
        pages: [
          Sheet(
            'Dashboard',
            layers: [
              Layer('text', props: {'text': 'Home'}),
            ],
          ),
          Sheet(
            'Dashboard',
            layers: [
              Layer('text', props: {'text': 'Copy'}),
            ],
          ),
          Sheet(
            '详情页',
            layers: [
              Layer('button', props: {'name': 'Back'}),
            ],
          ),
        ],
      );
      final code = const DartWidgetExporter().exportDocument(
        design,
        allPages: true,
      );

      expect(code, contains('class Dashboard extends StatelessWidget'));
      expect(code, contains('class Dashboard2 extends StatelessWidget'));
      expect(code, contains('class StudioPage3 extends StatelessWidget'));
    });

    test('Golden output for structured FlowLayout screen', () {
      final title = Layer(
        'text',
        id: 'layer_title',
        group: 'header_flow',
        props: {
          'name': 'Header Title',
          'x': 24,
          'y': 20,
          'w': 200,
          'h': 32,
          'text': 'Workspace',
          'font': 24,
          'bold': true,
        },
      );
      final action = Layer(
        'button',
        id: 'layer_save',
        group: 'header_flow',
        props: {
          'name': 'Save',
          'x': 240,
          'y': 20,
          'w': 120,
          'h': 40,
          'text': 'Save',
        },
      );
      final page = Sheet(
        'Header',
        width: 800,
        height: 480,
        layers: [title, action],
        flows: {
          'header_flow': FlowLayout(
            axis: 'row',
            gap: 16,
            cross: 'center',
            members: ['layer_title', 'layer_save'],
          ),
        },
      );
      final actual = const DartWidgetExporter().exportPage(
        Design(seed: '#315EE8', dark: false, pages: [page]),
        page,
        className: 'HeaderScreen',
      );

      const expected = '''
// Generated by Aether Studio. Dependencies: flutter and aether_ui.
import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/widgets.dart';

class HeaderScreen extends StatelessWidget {
  const HeaderScreen({
    super.key,
    this.inheritTheme = true,
    this.onSaveTap,
  });

  final bool inheritTheme;
  final VoidCallback? onSaveTap;

  @override
  Widget build(BuildContext context) {
    final AetherThemeData? inheritedTheme = inheritTheme
        ? AetherTheme.maybeOf(context)
        : null;
    final AetherThemeData theme =
        inheritedTheme ??
        AetherThemeData(
          seedColor: const Color(0xFF315EE8),
          brightness: Brightness.light,
        );
    final AetherColorPalette palette = theme.colors;
    final Widget content = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 800;
        final double height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 480;
        return SizedBox(
          width: width,
          height: height,
          child: ColoredBox(
            color: palette.surface,
            child: DefaultTextStyle(
              style: theme.typography.style(AetherTypeRole.bodyMedium).copyWith(
                color: palette.onSurface,
              ),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: <Widget>[
                  Positioned(
                    left: 24,
                    top: 20,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        SizedBox(
                          width: 200,
                          height: 32,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Workspace',
                              textAlign: TextAlign.left,
                              style: theme.typography.style(AetherTypeRole.bodyMedium).copyWith(
                                color: palette.onSurface,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                height: 1.18,
                                letterSpacing: 0,
                                fontStyle: FontStyle.normal,
                                decoration: TextDecoration.none,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 120,
                          height: 40,
                          child: AetherButton(
                            label: 'Save',
                            variant: AetherButtonVariant.filled,
                            tone: AetherTone.primary,
                            pill: true,
                            onPressed: onSaveTap,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (inheritedTheme != null) {
      return content;
    }
    return AetherTheme(
      data: theme,
      child: AetherOverlayHost(child: content),
    );
  }
}
''';

      expect(actual, expected);
    });

    test(
      'Generated Dart files pass dart analyze with zero errors or warnings',
      () async {
        final scratch = Directory(
          '${Directory.current.path}/build/exporter_analyze_check',
        );
        if (scratch.existsSync()) {
          scratch.deleteSync(recursive: true);
        }
        scratch.createSync(recursive: true);
        addTearDown(() {
          if (scratch.existsSync()) {
            scratch.deleteSync(recursive: true);
          }
        });

        const exporter = DartWidgetExporter();

        // 1. All 24 catalog components + anchored + opacity + custom colors.
        final allLayers = <Layer>[];
        var y = 16.0;
        for (final type in catalog.keys) {
          allLayers.add(
            Layer(
              type,
              props: {
                'name': 'All $type',
                'x': 16.0,
                'y': y,
                if (type == 'image') 'asset': _samplePngBase64,
                if (type == 'panel') ...{'border': true, 'stroke': '#334455'},
                if (type == 'ellipse') ...{'border': true, 'stroke': '#223344'},
                if (type == 'button') 'icon': 'check',
                if (type == 'text') ...{
                  'text': "Hello \$world 'quoted'\nline2",
                  'bold': true,
                  'italic': true,
                  'underline': true,
                },
                if (type == 'card') 'opacity': 0.85,
                if (type == 'progress') 'anchorX': 'stretch',
                if (type == 'badge') 'anchorX': 'end',
                if (type == 'tag') 'anchorY': 'center',
              },
            ),
          );
          y += 80;
        }
        final allPage = Sheet(
          'AllCatalog',
          width: 1280,
          height: 2400,
          layers: allLayers,
        );
        File('${scratch.path}/all_catalog.dart').writeAsStringSync(
          exporter.exportPage(
            Design(seed: '#2563EB', dark: true, pages: [allPage]),
            allPage,
            className: 'AllCatalogScreen',
          ),
        );

        // 2. FlowLayout + hidden + invalid image + duplicate names.
        final f1 = Layer(
          'button',
          id: 'f1',
          group: 'g1',
          props: {'name': '确认', 'x': 20, 'y': 20},
        );
        final f2 = Layer(
          'button',
          id: 'f2',
          group: 'g1',
          props: {'name': '确认', 'x': 180, 'y': 20, 'enabled': false},
        );
        final brokenImg = Layer(
          'image',
          props: {'name': 'Broken', 'x': 20, 'y': 100, 'asset': 'abc'},
        );
        final emptyImg = Layer(
          'image',
          props: {'name': 'Empty', 'x': 300, 'y': 100},
        );
        final hidden = Layer(
          'switch',
          props: {'name': 'Hidden Toggle', 'hidden': true},
        );
        final flowPage = Sheet(
          'FlowAndEdge',
          background: '#111827',
          layers: [f1, f2, brokenImg, emptyImg, hidden],
          flows: {
            'g1': FlowLayout(
              axis: 'row',
              gap: 12,
              cross: 'center',
              members: ['f1', 'f2'],
            ),
          },
        );
        File('${scratch.path}/flow_edge.dart').writeAsStringSync(
          exporter.exportPage(
            Design(pages: [flowPage]),
            flowPage,
            className: 'FlowEdgeScreen',
          ),
        );

        // 3. Empty page + multi-page export.
        final multiDesign = Design(
          pages: [
            Sheet('EmptyPage', background: '#FFFFFF'),
            Sheet('Second Page', layers: [Layer('divider')]),
          ],
        );
        File('${scratch.path}/multi_page.dart').writeAsStringSync(
          exporter.exportDocument(multiDesign, allPages: true),
        );

        final result = await Process.run(
          'dart',
          ['analyze', scratch.path],
          stdoutEncoding: utf8,
          stderrEncoding: utf8,
        );
        expect(
          result.exitCode,
          0,
          reason: 'dart analyze failed:\n${result.stdout}\n${result.stderr}',
        );
      },
    );
  });
}
