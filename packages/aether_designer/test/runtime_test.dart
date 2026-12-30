import 'package:aether_designer/aether_designer.dart';
import 'package:aether_ui/aether_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DesignSurface and Component', () {
    testWidgets('renders all 24 catalog component types without exceptions', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final layers = <Layer>[];
      var col = 0;
      var row = 0;
      for (final type in catalog.keys) {
        layers.add(
          Layer(
            type,
            id: 'layer_$type',
            props: {'x': 16.0 + col * 200.0, 'y': 16.0 + row * 120.0},
          ),
        );
        col++;
        if (col >= 6) {
          col = 0;
          row++;
        }
      }

      final page = Sheet('Catalog', width: 1260, height: 600, layers: layers);
      final doc = Design(pages: [page]);

      await tester.pumpWidget(
        MaterialApp(
          home: AetherShaderScope(
            forceFallback: true,
            child: DesignSurface(design: doc, page: page),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.byType(Component), findsNWidgets(catalog.length));
    });

    testWidgets(
      'omits hidden layers, renders overrides and copyPreview ghosts',
      (tester) async {
        final visible = Layer(
          'text',
          id: 'v1',
          props: {'text': 'Visible', 'x': 10.0, 'y': 10.0},
        );
        final hidden = Layer(
          'text',
          id: 'h1',
          props: {'text': 'Hidden', 'hidden': true},
        );
        final page = Sheet(
          'P',
          width: 400,
          height: 300,
          layers: [visible, hidden],
        );
        final doc = Design(pages: [page]);

        await tester.pumpWidget(
          MaterialApp(
            home: AetherShaderScope(
              forceFallback: true,
              child: DesignSurface(
                design: doc,
                page: page,
                copyPreview: true,
                overrides: const {'v1': Rect.fromLTWH(120, 80, 200, 40)},
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Hidden'), findsNothing);
        // Both original and copyPreview ghost render.
        expect(find.text('Visible'), findsNWidgets(2));
        expect(find.byKey(const ValueKey('ghost-v1')), findsOneWidget);
      },
    );

    testWidgets(
      'non-interactive ignores taps; interactive triggers onAction and simulates control values',
      (tester) async {
        final actions = <String>[];
        final button = Layer(
          'button',
          id: 'btn1',
          props: {'text': 'Run', 'x': 20.0, 'y': 20.0, 'w': 140.0, 'h': 48.0},
        );
        final toggle = Layer(
          'switch',
          id: 'sw1',
          props: {
            'text': 'Active',
            'checked': false,
            'x': 20.0,
            'y': 90.0,
            'w': 160.0,
            'h': 44.0,
          },
        );
        final page = Sheet(
          'P',
          width: 400,
          height: 300,
          layers: [button, toggle],
        );
        final doc = Design(pages: [page]);

        Widget buildSurface({required bool interactive}) => MaterialApp(
          home: AetherShaderScope(
            forceFallback: true,
            child: DesignSurface(
              design: doc,
              page: page,
              interactive: interactive,
              onAction: actions.add,
            ),
          ),
        );

        // Non-interactive ignores pointer taps.
        await tester.pumpWidget(buildSurface(interactive: false));
        await tester.pump();
        await tester.tap(find.text('Run'), warnIfMissed: false);
        await tester.pump();
        expect(actions, isEmpty);

        // Interactive invokes onAction and updates simulated switch state.
        await tester.pumpWidget(buildSurface(interactive: true));
        await tester.pump();
        await tester.tap(find.text('Run'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(actions, ['btn1']);

        await tester.tap(find.text('Active'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(actions, ['btn1', 'sw1']);
        expect(
          tester.widget<AetherSwitch>(find.byType(AetherSwitch)).value,
          isTrue,
        );
      },
    );
  });

  group('DesignPlayer', () {
    testWidgets(
      'navigates between pages via button target and supports responsive mode',
      (tester) async {
        final p1 = Sheet(
          'First',
          id: 'p1',
          width: 400,
          height: 300,
          layers: [
            Layer(
              'button',
              id: 'go',
              props: {
                'text': 'Go Second',
                'target': 'p2',
                'x': 40.0,
                'y': 40.0,
                'w': 160.0,
                'h': 48.0,
              },
            ),
          ],
        );
        final p2 = Sheet(
          'Second',
          id: 'p2',
          width: 400,
          height: 300,
          layers: [
            Layer(
              'text',
              id: 't2',
              props: {
                'text': 'Page Two',
                'x': 40.0,
                'y': 40.0,
                'w': 200.0,
                'h': 40.0,
              },
            ),
          ],
        );
        final doc = Design(pages: [p1, p2]);
        final clicked = <String>[];

        await tester.pumpWidget(
          MaterialApp(
            home: AetherShaderScope(
              forceFallback: true,
              child: SizedBox(
                width: 500,
                height: 360,
                child: DesignPlayer(
                  design: doc,
                  initialPage: 'p1',
                  responsive: true,
                  onAction: clicked.add,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Go Second'), findsOneWidget);
        expect(find.text('Page Two'), findsNothing);

        await tester.tap(find.text('Go Second'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(clicked, ['go']);
        expect(find.text('Page Two'), findsOneWidget);
        expect(find.text('Go Second'), findsNothing);
      },
    );
  });
}
