import 'package:aether_window/aether_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const g = AetherWindowHitGeometry(
    titleBarHeight: 38,
    maximizeButtonRect: Rect.fromLTWH(308, 0, 46, 38),
    interactiveRects: [
      Rect.fromLTWH(50, 0, 100, 38),
      Rect.fromLTWH(262, 0, 138, 38),
    ],
    dpr: 2,
  );
  const size = Size(800, 600);
  for (final entry in {
    const Offset(2, 100): AetherWindowHit.left,
    const Offset(798, 100): AetherWindowHit.right,
    const Offset(250, 7): AetherWindowHit.top,
    const Offset(250, 590): AetherWindowHit.bottom,
    const Offset(19, 19): AetherWindowHit.topLeft,
    const Offset(792, 7): AetherWindowHit.topRight,
    const Offset(19, 581): AetherWindowHit.bottomLeft,
    const Offset(782, 581): AetherWindowHit.bottomRight,
  }.entries) {
    test('resize ${entry.value.name}', () {
      expect(g.hitTest(entry.key, size), entry.value);
    });
  }
  test('DPI and compact top / close-button right resize edges', () {
    expect(g.hitTest(const Offset(792, 10), size), AetherWindowHit.right);
    expect(g.hitTest(const Offset(791, 10), size), AetherWindowHit.client);
    expect(g.hitTest(const Offset(789, 100), size), AetherWindowHit.right);
    expect(g.hitTest(const Offset(250, 8), size), AetherWindowHit.client);
    expect(
      g.hitTest(const Offset(250, 9), size, dpi: 96),
      AetherWindowHit.client,
    );
    expect(g.hitTest(const Offset(250, 3), size, dpi: 48), AetherWindowHit.top);
  });
  test('zoom disables resizing, Snap wins over button exclusion', () {
    expect(
      g.hitTest(const Offset(1, 1), size, maximized: true),
      AetherWindowHit.caption,
    );
    expect(
      g.hitTest(const Offset(799, 599), size, maximized: true),
      AetherWindowHit.client,
    );
    expect(
      g.hitTest(const Offset(650, 30), size),
      AetherWindowHit.maximizeButton,
    );
    expect(
      g.hitTest(const Offset(650, 0), size, maximized: true),
      AetherWindowHit.maximizeButton,
    );
  });
  test('caption excludes inputs and buttons', () {
    for (final x in [150.0, 580.0, 740.0]) {
      expect(g.hitTest(Offset(x, 30), size), AetherWindowHit.client);
    }
    expect(g.hitTest(const Offset(350, 30), size), AetherWindowHit.caption);
    expect(g.hitTest(const Offset(350, 76), size), AetherWindowHit.client);
  });
  testWidgets('channel methods, state and detach', (tester) async {
    const channel = MethodChannel('test.chrome');
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'attach' ? true : null;
    });
    final activeEvents = <bool>[];
    var focusLosses = 0;
    final controller = AetherWindowController(
      channel: channel,
      onActiveChanged: activeEvents.add,
      onFocusLost: () => focusLosses++,
    );
    var changes = 0;
    controller.addListener(() => changes++);
    expect(await controller.attach(), isTrue);
    Future<void> pushState(Map<String, Object?> payload) =>
        messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall('stateChanged', payload)),
          (_) {},
        );
    await pushState(const {
      'maximized': true,
      'minimized': false,
      'fullscreen': true,
      'alwaysOnTop': true,
      'active': true,
      'maximizeHovered': true,
      'maximizePressed': true,
      'dpi': 144,
    });
    expect(changes, 1);
    expect(controller.state.maximized, isTrue);
    expect(controller.state.fullscreen, isTrue);
    expect(controller.state.alwaysOnTop, isTrue);
    expect(controller.state.active, isTrue);
    expect(controller.state.maximizeHovered, isTrue);
    expect(controller.state.maximizePressed, isTrue);
    expect(controller.state.dpi, 144);
    expect(activeEvents, [true]);
    expect(focusLosses, 0);
    await pushState(const {
      'maximized': false,
      'minimized': false,
      'fullscreen': false,
      'alwaysOnTop': false,
      'active': false,
      'dpi': 96,
    });
    await pushState(const {'active': false, 'dpi': 96});
    expect(controller.state.fullscreen, isFalse);
    expect(controller.state.alwaysOnTop, isFalse);
    expect(activeEvents, [true, false]);
    expect(focusLosses, 1);
    await controller.setDarkMode(true);
    await controller.setCornerPreference(AetherCornerPreference.roundSmall);
    await controller.setBackdrop(AetherBackdrop.tabbed);
    await controller.setHitRegions(g);
    await controller.minimize();
    await controller.toggleMaximize();
    await controller.setFullScreen(true);
    await controller.toggleFullScreen();
    await controller.setAlwaysOnTop(true);
    await controller.startDrag();
    await controller.close();
    await controller.detach();
    await controller.close();
    controller.dispose();
    expect(calls.map((e) => e.method), [
      'attach',
      'setDarkMode',
      'setCornerPreference',
      'setBackdrop',
      'setHitRegions',
      'minimize',
      'toggleMaximize',
      'setFullScreen',
      'toggleFullScreen',
      'setAlwaysOnTop',
      'startDrag',
      'close',
      'detach',
    ]);
    expect(calls[2].arguments, 3);
    expect(calls[3].arguments, 4);
    expect(calls[4].arguments, g.toMap());
    expect(calls[7].arguments, isTrue);
    expect(calls[9].arguments, isTrue);
  });
  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.windows,
    TargetPlatform.linux,
  ]) {
    testWidgets('no plugin on $platform', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        final c = AetherWindowController();
        expect(await c.attach(), isFalse);
        await c.setHitRegions(g);
        await c.minimize();
        await c.toggleMaximize();
        await c.startDrag();
        await c.close();
        c.dispose();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets(
    'multi-window viewId routing, tool window, opacity and displays',
    (tester) async {
      const channel = MethodChannel('test.multi');
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      const displayMap = <String, Object>{
        'bounds': <double>[0, 0, 1920, 1080],
        'workArea': <double>[0, 0, 1920, 1032],
        'scaleFactor': 1.25,
        'primary': true,
      };
      const secondDisplayMap = <String, Object>{
        'bounds': <double>[1920, 0, 2560, 1440],
        'workArea': <double>[1920, 0, 2560, 1392],
        'scaleFactor': 1.5,
        'primary': false,
      };
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'attach' => true,
          'getBounds' => const <double>[120, 80, 420, 300],
          'getScreenWorkArea' =>
            (call.arguments is Map &&
                    (call.arguments as Map<Object?, Object?>)['viewId'] == 2)
                ? secondDisplayMap
                : displayMap,
          'getDisplays' => const [displayMap, secondDisplayMap],
          _ => null,
        };
      });
      final c1 = AetherWindowController(viewId: 1, channel: channel);
      final c2 = AetherWindowController(viewId: 2, channel: channel);
      // Display queries work before attach().
      final preWork = await c1.getScreenWorkArea();
      expect(
        preWork,
        const AetherDisplayInfo(
          bounds: Rect.fromLTWH(0, 0, 1920, 1080),
          workArea: Rect.fromLTWH(0, 0, 1920, 1032),
          scaleFactor: 1.25,
          primary: true,
        ),
      );
      final displays = await c1.getDisplays();
      expect(displays, hasLength(2));
      expect(displays[1].primary, isFalse);

      expect(await c1.attach(), isTrue);
      expect(await c2.attach(), isTrue);

      Future<void> pushState(Map<String, Object?> payload) =>
          messenger.handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(MethodCall('stateChanged', payload)),
            (_) {},
          );
      await pushState(const {
        'viewId': 2,
        'toolWindow': true,
        'opacity': 0.72,
        'active': true,
        'dpi': 144,
      });
      expect(c1.state.toolWindow, isFalse);
      expect(c1.state.opacity, 1.0);
      expect(c2.state.toolWindow, isTrue);
      expect(c2.state.opacity, closeTo(0.72, 1e-6));
      expect(c2.state.active, isTrue);
      expect(c2.state.dpi, 144);

      await c2.setToolWindow(true);
      await c2.setOpacity(1.5);
      await c2.setOpacity(-0.2);
      expect(await c2.getBounds(), const Rect.fromLTWH(120, 80, 420, 300));
      await c2.setBounds(
        const Rect.fromLTWH(200, 100, 360, 240),
        activate: true,
      );
      await c2.setPosition(const Offset(50, 60));
      expect(
        (await c2.getScreenWorkArea())?.bounds,
        const Rect.fromLTWH(1920, 0, 2560, 1440),
      );
      await c2.setDarkMode(true);
      await c2.setHitRegions(g);

      expect(
        calls.firstWhere((e) => e.method == 'setToolWindow').arguments,
        const {'viewId': 2, 'value': true},
      );
      final opacityCalls = calls
          .where((e) => e.method == 'setOpacity')
          .toList();
      expect(opacityCalls[0].arguments, const {'viewId': 2, 'value': 1.0});
      expect(opacityCalls[1].arguments, const {'viewId': 2, 'value': 0.0});
      expect(calls.firstWhere((e) => e.method == 'setBounds').arguments, const {
        'left': 200.0,
        'top': 100.0,
        'width': 360.0,
        'height': 240.0,
        'activate': true,
        'viewId': 2,
      });
      expect(
        calls.firstWhere((e) => e.method == 'setPosition').arguments,
        const {'left': 50.0, 'top': 60.0, 'activate': false, 'viewId': 2},
      );
      expect(calls.firstWhere((e) => e.method == 'setHitRegions').arguments, {
        ...g.toMap(),
        'viewId': 2,
      });

      await c1.detach();
      await c2.detach();
      c1.dispose();
      c2.dispose();
    },
  );

  test('AetherForegroundWindowInfo parsing, equality, and hashCode', () {
    const map = <String, Object>{
      'windowId': 0x1234,
      'processId': 4242,
      'isCurrentProcess': true,
      'isManagedWindow': true,
      'managedViewId': 7,
      'title': 'Aether Dock',
    };
    final a = AetherForegroundWindowInfo.fromMap(map);
    const b = AetherForegroundWindowInfo(
      windowId: 0x1234,
      processId: 4242,
      isCurrentProcess: true,
      isManagedWindow: true,
      managedViewId: 7,
      title: 'Aether Dock',
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(
      AetherForegroundWindowInfo.fromMap(const {'title': 'missing'}),
      isNull,
    );
    final minimal = AetherForegroundWindowInfo.fromMap(const {
      'windowId': 99,
      'title': '',
    });
    expect(minimal, const AetherForegroundWindowInfo(windowId: 99));
  });

  testWidgets(
    'foreground window query and ref-counted watch lifecycle across controllers',
    (tester) async {
      const channel = MethodChannel('test.foreground');
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      const fgMap = <String, Object>{
        'windowId': 1001,
        'processId': 500,
        'isCurrentProcess': false,
        'isManagedWindow': false,
        'title': 'External App',
      };
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'attach' => true,
          'setForegroundWindowListener' => true,
          'getForegroundWindow' => fgMap,
          _ => null,
        };
      });

      final events1 = <AetherForegroundWindowInfo>[];
      final events2 = <AetherForegroundWindowInfo>[];
      var notifyCount1 = 0;

      final c1 = AetherWindowController(
        viewId: 1,
        channel: channel,
        onForegroundWindowChanged: events1.add,
      )..addListener(() => notifyCount1++);
      final c2 = AetherWindowController(
        viewId: 2,
        channel: channel,
        onForegroundWindowChanged: events2.add,
      );

      // Query works before attach().
      expect(
        await c1.getForegroundWindow(),
        const AetherForegroundWindowInfo(
          windowId: 1001,
          processId: 500,
          isCurrentProcess: false,
          isManagedWindow: false,
          title: 'External App',
        ),
      );

      // attach() auto-starts watch when onForegroundWindowChanged is set.
      expect(await c1.attach(), isTrue);
      expect(c1.isWatchingForegroundWindow, isTrue);
      expect(
        calls.where((e) => e.method == 'setForegroundWindowListener').length,
        1,
      );

      // Second watcher on the same channel shares the native listener (0->1 only).
      expect(await c2.startForegroundWindowWatch(), isTrue);
      expect(c2.isWatchingForegroundWindow, isTrue);
      expect(
        calls.where((e) => e.method == 'setForegroundWindowListener').length,
        1,
      );

      Future<void> pushFg(Map<String, Object?> payload) =>
          messenger.handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(
              MethodCall('foregroundWindowChanged', payload),
            ),
            (_) {},
          );
      await pushFg(const {
        'windowId': 2002,
        'processId': 777,
        'isCurrentProcess': true,
        'isManagedWindow': true,
        'managedViewId': 1,
        'title': 'Editor',
      });
      expect(events1, hasLength(1));
      expect(notifyCount1, 1);
      expect(c1.foregroundWindow?.windowId, 2002);
      expect(c2.foregroundWindow?.windowId, 2002);
      expect(c2.foregroundWindow?.managedViewId, 1);

      // Detaching c1 leaves native listener active until c2 stops.
      await c1.detach();
      expect(c1.isWatchingForegroundWindow, isFalse);
      expect(
        calls.where((e) => e.method == 'setForegroundWindowListener').length,
        1,
      );

      await c2.stopForegroundWindowWatch();
      expect(c2.isWatchingForegroundWindow, isFalse);
      final listenerCalls = calls
          .where((e) => e.method == 'setForegroundWindowListener')
          .toList();
      expect(listenerCalls, hasLength(2));
      expect(listenerCalls[0].arguments, isTrue);
      expect(listenerCalls[1].arguments, isFalse);

      // Missing plugin returns null/false safely.
      const missingChannel = MethodChannel('test.foreground.missing');
      messenger.setMockMethodCallHandler(
        missingChannel,
        (_) => throw MissingPluginException(),
      );
      final missing = AetherWindowController(channel: missingChannel);
      expect(await missing.getForegroundWindow(), isNull);
      expect(await missing.startForegroundWindowWatch(), isFalse);
      expect(missing.isWatchingForegroundWindow, isFalse);

      c1.dispose();
      c2.dispose();
      missing.dispose();
    },
  );
}
