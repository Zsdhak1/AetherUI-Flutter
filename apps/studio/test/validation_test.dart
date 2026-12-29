import 'package:aether_designer/aether_designer.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher throwsFormatWith(String message) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', message),
);

void main() {
  group('Base64 image validation', () {
    test(
      'accepts 8,000,000-character valid base64 without StackOverflowError',
      () {
        final payload = '${'A' * 7999998}==';
        expect(payload.length, 8000000);
        final layer = Layer('image', props: {'asset': payload});
        layer.check();
        final doc = Design(
          pages: [
            Sheet('P1', layers: [layer]),
          ],
        );
        doc.check();
        expect(doc.pages.single.layers.single.s('asset').length, 8000000);
      },
    );

    test(
      'preserves exact regex semantics including non-multiple-of-4 lengths',
      () {
        for (final valid in [
          '',
          'A',
          'AB',
          'ABC',
          'A=',
          'A==',
          'AB=',
          'AB==',
          'AZaz09+/==',
        ]) {
          final layer = Layer('image', props: {'asset': valid});
          expect(() => layer.check(), returnsNormally);
        }
      },
    );

    test(
      'rejects invalid base64 inputs with exact FormatException message',
      () {
        final invalidAssets = <String>[
          '=',
          '==',
          '===',
          'A===',
          'A=B',
          'A=B=',
          'ABC!DEF',
          'ABC DEF',
          'ABC\nDEF',
          'ABC-DEF',
          'ABC_DEF',
          '图片数据',
          'A' * 8000001,
        ];
        for (final asset in invalidAssets) {
          expect(
            () => Layer('image', props: {'asset': asset}),
            throwsFormatWith('图片数据不正确'),
            reason: 'Expected rejection for asset length=${asset.length}',
          );
        }
      },
    );

    test('revalidates when asset changes and clears cache when emptied', () {
      final valid = 'ABCD' * 1000;
      final layer = Layer('image', props: {'asset': valid});
      layer.p['x'] = 42.0;
      layer.check();

      layer.p['asset'] = 'BAD!ASSET';
      expect(() => layer.check(), throwsFormatWith('图片数据不正确'));

      layer.p['asset'] = '';
      layer.check();
      layer.p['asset'] = valid;
      layer.check();

      final copy = layer.clone(fresh: true);
      expect(copy.id, isNot(layer.id));
      expect(copy.s('asset'), same(valid));
      copy.p['asset'] = 'A===';
      expect(copy.check, throwsFormatWith('图片数据不正确'));
      expect(layer.s('asset'), same(valid));
    });
  });

  group('Precomputed choices and full Design.check()', () {
    test('choices() returns unmodifiable lists preserving existing values', () {
      final buttonIcons = choices('icon', 'button');
      final icons = choices('icon', 'icon');
      expect(choices('icon', 'button'), same(buttonIcons));
      expect(choices('icon', 'icon'), same(icons));
      expect(buttonIcons.first, '');
      expect(buttonIcons.length, icons.length + 1);
      expect(() => buttonIcons.add('mutated'), throwsUnsupportedError);
      expect(() => icons.add('mutated'), throwsUnsupportedError);
      expect(() => choices('status', 'alert').add('x'), throwsUnsupportedError);
      expect(
        () => choices('variant', 'iconButton').add('x'),
        throwsUnsupportedError,
      );
      expect(() => choices('variant', 'card').add('x'), throwsUnsupportedError);
      expect(
        () => choices('variant', 'button').add('x'),
        throwsUnsupportedError,
      );
      expect(() => choices('tone', 'button').add('x'), throwsUnsupportedError);
      expect(() => choices('align', 'text').add('x'), throwsUnsupportedError);
      expect(() => choices('axis', 'divider').add('x'), throwsUnsupportedError);
      expect(() => choices('anchorX', 'text').add('x'), throwsUnsupportedError);
      expect(() => choices('fit', 'image').add('x'), throwsUnsupportedError);
      expect(() => choices('unknown', 'text').add('x'), throwsUnsupportedError);
    });

    test(
      'Design.check() without dirty set validates all layers unconditionally',
      () {
        final layer = Layer('text', props: {'text': 'ok'});
        final doc = Design(
          pages: [
            Sheet('P1', layers: [layer]),
          ],
        );
        doc.check();

        layer.p['font'] = 9999;
        expect(() => doc.check(), throwsFormatWith('font 超出范围 8 – 256'));
      },
    );

    test('dirty checks use frame-local layers and still validate targets', () {
      final text = Layer('text');
      final button = Layer('button', props: {'target': 'p2'});
      final doc = Design(
        pages: [
          Sheet('Page 1', layers: [text, button]),
          Sheet('Page 2', id: 'p2'),
        ],
      );
      doc.check();
      text.p['font'] = 9999;
      doc.check(dirty: {button});
      expect(
        () => doc.check(dirty: {text}),
        throwsFormatWith('font 超出范围 8 – 256'),
      );
      text.p['font'] = 22;
      doc.pages.removeLast();
      expect(() => doc.check(dirty: {}), throwsFormatWith('跳转目标不存在'));
    });

    test('empty dirty set still checks exact flow membership', () {
      final a = Layer('panel', group: 'g');
      final b = Layer('panel', group: 'g');
      final page = Sheet(
        'Page',
        layers: [a, b],
        flows: {
          'g': FlowLayout(
            axis: 'row',
            gap: 16,
            cross: 'start',
            members: [a.id, b.id],
          ),
        },
      );
      final doc = Design(pages: [page]);
      doc.check(dirty: {});
      b.group = '';
      page.layers.add(Layer('panel', group: 'g'));
      expect(() => doc.check(dirty: {}), throwsFormatWith('自动布局成员与组合不一致'));
    });
  });

  group('Incremental dirty-layer validation performance regression', () {
    test('editing non-image and moving image on 10 MB document avoids regex rescan', () {
      final img2mb = 'A' * 2000000;
      final pages = <Sheet>[
        for (var i = 0; i < 50; i++) Sheet('Page ${i + 1}', id: 'page_$i'),
      ];
      final first = pages.first;
      for (var i = 0; i < 5; i++) {
        first.layers.add(
          Layer('image', props: {'asset': img2mb, 'x': i * 10.0}),
        );
      }
      for (var i = 0; i < 50; i++) {
        first.layers.add(Layer('icon', props: {'icon': 'bolt', 'x': i * 5.0}));
      }
      for (var i = 0; i < 100; i++) {
        first.layers.add(
          Layer('panel', props: {'color': '#526DE8', 'x': i * 2.0}),
        );
      }
      for (var i = 0; i < 50; i++) {
        pages[i].layers.add(
          Layer('button', props: {'target': 'page_${(i + 1) % 50}'}),
        );
      }
      final textLayer = Layer('text', props: {'text': 'Hello', 'x': 10.0});
      first.layers.add(textLayer);

      final editor = Editor(Design(pages: pages));

      // Warm up JIT once.
      editor.select([textLayer.id]);
      editor.apply([
        {'op': 'move', 'dx': 1, 'dy': 0},
      ]);

      const runs = 5;
      final textSw = Stopwatch()..start();
      for (var i = 0; i < runs; i++) {
        editor.apply([
          {'op': 'move', 'dx': 1, 'dy': 0},
        ]);
      }
      textSw.stop();
      final avgTextMs = textSw.elapsedMicroseconds / 1000.0 / runs;

      final imageId = editor.page.layers
          .firstWhere((l) => l.type == 'image')
          .id;
      editor.select([imageId]);
      final imgSw = Stopwatch()..start();
      for (var i = 0; i < runs; i++) {
        editor.apply([
          {'op': 'move', 'dx': 1, 'dy': 0},
        ]);
      }
      imgSw.stop();
      final avgImgMs = imgSw.elapsedMicroseconds / 1000.0 / runs;

      // Baseline full-document regex rescanning took ~850-1000 ms per edit.
      expect(
        avgTextMs,
        lessThan(50.0),
        reason: 'Non-image edit averaged ${avgTextMs.toStringAsFixed(2)} ms',
      );
      expect(
        avgImgMs,
        lessThan(50.0),
        reason: 'Image move averaged ${avgImgMs.toStringAsFixed(2)} ms',
      );
    });
  });

  group('Atomic rollback across all Editor._execute commands', () {
    Editor makeEditor() {
      final p1 = Sheet('Page 1', id: 'p1');
      final p2 = Sheet('Page 2', id: 'p2');
      final text = Layer('text', id: 't1', props: {'x': 100.0, 'y': 100.0});
      final btn = Layer(
        'button',
        id: 'b1',
        props: {'x': 200.0, 'y': 100.0, 'target': 'p2'},
      );
      p1.layers.addAll([text, btn]);
      final e = Editor(Design(pages: [p1, p2]));
      e.select(['t1']);
      return e;
    }

    void expectAtomicFailure(Editor e, List<Json> commands, Matcher matcher) {
      final beforeDoc = e.current.doc.encode();
      final beforeSelection = Set<String>.from(e.current.selection);
      final beforePageId = e.current.pageId;
      expect(() => e.apply(commands), matcher);
      expect(e.current.doc.encode(), beforeDoc);
      expect(e.current.selection, beforeSelection);
      expect(e.current.pageId, beforePageId);
    }

    test('add rejects invalid type, props, and asset atomically', () {
      final e = makeEditor();
      expectAtomicFailure(e, [
        {'op': 'move', 'dx': 10},
        {'op': 'add', 'type': 'nonexistent'},
      ], throwsFormatException);
      expectAtomicFailure(e, [
        {
          'op': 'add',
          'type': 'image',
          'props': {'asset': '==='},
        },
      ], throwsFormatWith('图片数据不正确'));
    });

    test('patch rejects invalid properties and target atomically', () {
      final e = makeEditor();
      expectAtomicFailure(e, [
        {'op': 'move', 'dx': 10},
        {
          'op': 'patch',
          'props': {'color': 'not-a-color'},
        },
      ], throwsFormatWith('颜色格式 #RRGGBB'));
      expectAtomicFailure(e, [
        {
          'op': 'patch',
          'ids': ['b1'],
          'props': {'target': 'missing_page'},
        },
      ], throwsFormatWith('跳转目标不存在'));
    });

    test('move rejects out-of-range coordinates atomically', () {
      final e = makeEditor();
      expectAtomicFailure(e, [
        {'op': 'move', 'dx': 20000, 'dy': 0},
      ], throwsFormatWith('x 超出范围 -16384 – 16384'));
    });

    test('repeated nudges validate before merging undo history', () {
      final e = makeEditor();
      e.nudge(const Offset(1, 0), repeat: false);
      e.nudge(const Offset(1, 0), repeat: true);
      expect(e.selected.single.rect.left, 102);
      final revision = e.token;
      expect(
        () => e.nudge(const Offset(20000, 0), repeat: true),
        throwsFormatWith('x 超出范围 -16384 – 16384'),
      );
      expect(e.token, revision);
      expect(e.past, hasLength(1));
      e.undo();
      expect(e.selected.single.rect.left, 100);
    });

    test('reflow rejects an indirect out-of-range move atomically', () {
      final e = makeEditor();
      e.select(['t1', 'b1']);
      e.apply([
        {'op': 'move', 'dx': 16000},
        {'op': 'flow', 'action': 'set', 'gap': 16},
      ]);
      expect(e.page.layers.last.rect.left, 16316);
      e.select(['t1'], individual: true);
      expectAtomicFailure(e, [
        {
          'op': 'patch',
          'props': {'w': 300},
        },
      ], throwsFormatWith('x 超出范围 -16384 – 16384'));
    });

    test(
      'duplicate rejects out-of-range offset and asset overflow atomically',
      () {
        final e = makeEditor();
        expectAtomicFailure(e, [
          {'op': 'duplicate', 'dx': 20000, 'dy': 0},
        ], throwsFormatWith('x 超出范围 -16384 – 16384'));

        // Total asset limit (24,000,000 chars) enforced on duplicate.
        final img6mb = 'A' * 6000000;
        final bigDoc = Design(
          pages: [
            Sheet(
              'Big',
              layers: [
                Layer('image', id: 'i1', props: {'asset': img6mb}),
                Layer('image', id: 'i2', props: {'asset': img6mb}),
                Layer('image', id: 'i3', props: {'asset': img6mb}),
                Layer('image', id: 'i4', props: {'asset': img6mb}),
              ],
            ),
          ],
        );
        final bigEditor = Editor(bigDoc);
        bigEditor.select(['i1']);
        expectAtomicFailure(bigEditor, [
          {'op': 'duplicate'},
        ], throwsFormatWith('文档过大'));
      },
    );

    test('paste rejects invalid layer and out-of-range offset atomically', () {
      final e = makeEditor();
      final validJson = e.page.layers.first.toJson();
      expectAtomicFailure(e, [
        {
          'op': 'paste',
          'layers': [validJson],
          'dx': 20000,
          'dy': 0,
        },
      ], throwsFormatWith('x 超出范围 -16384 – 16384'));
      expectAtomicFailure(e, [
        {
          'op': 'paste',
          'layers': [
            {
              'id': 'bad1',
              'type': 'image',
              'props': {'asset': 'A=B'},
            },
          ],
        },
      ], throwsFormatWith('图片数据不正确'));
    });

    test('resizePage rejects invalid dimensions and background atomically', () {
      final e = makeEditor();
      expectAtomicFailure(e, [
        {'op': 'resizePage', 'width': 100, 'height': 720},
      ], throwsFormatWith('页面或尺寸无效 (160×120 至 4096×4096)'));
      expectAtomicFailure(e, [
        {'op': 'resizePage', 'background': 'bad'},
      ], throwsFormatWith('页面或尺寸无效 (160×120 至 4096×4096)'));
    });

    test('page rejects invalid actions, locked target cleanup, and last-page delete atomically', () {
      final e = makeEditor();
      expectAtomicFailure(e, [
        {'op': 'page', 'action': 'unknown'},
      ], throwsFormatWith('未知页面操作'));

      // Lock button on p1 that targets p2, then try deleting p2.
      e.apply([
        {
          'op': 'patch',
          'ids': ['b1'],
          'props': {'locked': true},
        },
      ]);
      e.switchPage('p2');
      expectAtomicFailure(e, [
        {'op': 'page', 'action': 'delete'},
      ], throwsFormatException);

      // Single-page editor cannot delete its only page.
      final single = Editor(Design());
      expectAtomicFailure(single, [
        {'op': 'page', 'action': 'delete'},
      ], throwsFormatWith('至少保留一页'));
    });

    test('theme rejects invalid seed color atomically', () {
      final e = makeEditor();
      expectAtomicFailure(e, [
        {'op': 'move', 'dx': 5},
        {'op': 'theme', 'seed': 'not-a-hex'},
      ], throwsFormatWith('主题或页面数量无效'));
    });

    test('semantic color tokens accept valid AetherColorPalette roles and reject invalid tokens', () {
      for (final role in colorTokenRoles) {
        final token = 'token:$role';
        expect(isColor(token), isTrue);
        final layer = Layer('panel', props: {'color': token, 'stroke': token});
        expect(() => layer.check(), returnsNormally);
      }
      for (final bad in [
        'token:',
        'token:unknownRole',
        'token:Surface',
        'primary',
      ]) {
        expect(isColor(bad), isFalse);
        expect(
          () => Layer('panel', props: {'color': bad}),
          throwsFormatWith('颜色格式 #RRGGBB'),
        );
      }
      final e = makeEditor();
      e.apply([
        {'op': 'resizePage', 'background': 'token:surfaceContainerLow'},
      ]);
      expect(e.page.background, 'token:surfaceContainerLow');
      expectAtomicFailure(e, [
        {'op': 'resizePage', 'background': 'token:notARole'},
      ], throwsFormatWith('页面或尺寸无效 (160×120 至 4096×4096)'));
      expectAtomicFailure(e, [
        {'op': 'theme', 'seed': 'token:primary'},
      ], throwsFormatWith('主题或页面数量无效'));
    });

    test('instance and ComponentDef validation rejects missing refs, bad slots, and cycles', () {
      final slot = Layer('text', id: 's1', props: {'text': 'hello'});
      final defA = ComponentDef(
        'A',
        id: 'compA',
        width: 100,
        height: 40,
        layers: [slot],
      );
      final missingRefDoc = Design(
        components: {'compA': defA},
        pages: [
          Sheet(
            'P1',
            layers: [
              Layer('instance', props: {'componentId': 'missingComp'}),
            ],
          ),
        ],
      );
      expect(() => missingRefDoc.check(), throwsFormatWith('引用的组件不存在'));

      final badSlotDoc = Design(
        components: {'compA': defA},
        pages: [
          Sheet(
            'P1',
            layers: [
              Layer(
                'instance',
                props: {
                  'componentId': 'compA',
                  'overrides': {
                    'unknownSlot': {'text': 'x'},
                  },
                },
              ),
            ],
          ),
        ],
      );
      expect(() => badSlotDoc.check(), throwsFormatWith('组件覆盖目标不存在'));

      expect(
        () => Layer(
          'instance',
          props: {
            'componentId': 'compA',
            'overrides': {
              's1': {'x': 10},
            },
          },
        ),
        throwsFormatWith('组件覆盖不允许修改 x'),
      );

      // Direct self-cycle: compA -> compA.
      final selfCycle = Design(
        components: {
          'compA': ComponentDef(
            'A',
            id: 'compA',
            width: 100,
            height: 40,
            layers: [
              Layer('instance', id: 'self', props: {'componentId': 'compA'}),
            ],
          ),
        },
      );
      expect(() => selfCycle.check(), throwsFormatWith('检测到循环组件引用'));

      // Indirect cycle: compA -> compB -> compA.
      final indirectCycle = Design(
        components: {
          'compA': ComponentDef(
            'A',
            id: 'compA',
            width: 100,
            height: 40,
            layers: [
              Layer('instance', id: 'toB', props: {'componentId': 'compB'}),
            ],
          ),
          'compB': ComponentDef(
            'B',
            id: 'compB',
            width: 100,
            height: 40,
            layers: [
              Layer('instance', id: 'toA', props: {'componentId': 'compA'}),
            ],
          ),
        },
      );
      expect(() => indirectCycle.check(), throwsFormatWith('检测到循环组件引用'));
    });

    test('theme command validates all 7 AetherUI theme and optical axes atomically', () {
      final e = makeEditor();
      e.apply([
        {
          'op': 'theme',
          'seed': '#099573',
          'dark': true,
          'variant': 'vibrant',
          'contrastLevel': 0.5,
          'density': 'compact',
          'surfacePreset': 'subtle',
          'backlightMode': 'orbit',
          'backlightTone': 'warning',
          'backlightIntensity': 0.6,
        },
      ]);
      expect(e.current.doc.variant, 'vibrant');
      expect(e.current.doc.contrastLevel, 0.5);
      expect(e.current.doc.density, 'compact');
      expect(e.current.doc.surfacePreset, 'subtle');
      expect(e.current.doc.backlightMode, 'orbit');
      expect(e.current.doc.backlightTone, 'warning');
      expect(e.current.doc.backlightIntensity, 0.6);

      for (final bad in <Json>[
        {'variant': 'bogus'},
        {'contrastLevel': 1.5},
        {'contrastLevel': -0.1},
        {'density': 'huge'},
        {'surfacePreset': 'glossy'},
        {'backlightMode': 'laser'},
        {'backlightTone': 'neon'},
        {'backlightIntensity': 2.0},
      ]) {
        expectAtomicFailure(e, [
          {'op': 'theme', ...bad},
        ], throwsFormatWith('主题或页面数量无效'));
      }
    });
  });
}
