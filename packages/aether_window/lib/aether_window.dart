import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;

enum AetherCornerPreference { systemDefault, none, round, roundSmall }

enum AetherBackdrop { none, mica, acrylic, tabbed }

enum AetherWindowHit {
  client,
  caption,
  maximizeButton,
  left,
  right,
  top,
  bottom,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
}

Rect? _parseRect(Object? raw) {
  if (raw is! List<Object?> || raw.length != 4) return null;
  final a = raw[0];
  final b = raw[1];
  final c = raw[2];
  final d = raw[3];
  if (a is! num || b is! num || c is! num || d is! num) return null;
  return Rect.fromLTWH(a.toDouble(), b.toDouble(), c.toDouble(), d.toDouble());
}

/// Screen monitor metrics in physical screen pixels.
@immutable
class AetherDisplayInfo {
  const AetherDisplayInfo({
    required this.bounds,
    required this.workArea,
    required this.scaleFactor,
    this.primary = false,
  }) : assert(scaleFactor > 0);

  final Rect bounds;
  final Rect workArea;
  final double scaleFactor;
  final bool primary;

  static AetherDisplayInfo? fromMap(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    final bounds = _parseRect(raw['bounds']);
    final workArea = _parseRect(raw['workArea']);
    final scale = raw['scaleFactor'];
    if (bounds == null || workArea == null || scale is! num || scale <= 0) {
      return null;
    }
    return AetherDisplayInfo(
      bounds: bounds,
      workArea: workArea,
      scaleFactor: scale.toDouble(),
      primary: raw['primary'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AetherDisplayInfo &&
          other.bounds == bounds &&
          other.workArea == workArea &&
          other.scaleFactor == scaleFactor &&
          other.primary == primary;

  @override
  int get hashCode => Object.hash(bounds, workArea, scaleFactor, primary);
}

/// Snapshot of the current OS foreground window.
@immutable
class AetherForegroundWindowInfo {
  const AetherForegroundWindowInfo({
    required this.windowId,
    this.processId,
    this.isCurrentProcess = false,
    this.isManagedWindow = false,
    this.managedViewId,
    this.title,
  });

  /// Native window handle/identifier (`HWND` cast to `int` on Windows,
  /// `GtkWindow*` on Linux when active, or `0` when unknown/inactive).
  final int windowId;

  /// Owning OS process ID when available.
  final int? processId;

  /// Whether the foreground window belongs to the current process.
  final bool isCurrentProcess;

  /// Whether the foreground window matches an attached [AetherWindowController].
  final bool isManagedWindow;

  /// Managed view ID when [isManagedWindow] is true and the controller uses one.
  final int? managedViewId;

  /// Window title text when available and non-empty.
  final String? title;

  static AetherForegroundWindowInfo? fromMap(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    final rawWindowId = raw['windowId'];
    if (rawWindowId is! num) return null;
    final rawPid = raw['processId'];
    final rawViewId = raw['managedViewId'];
    final rawTitle = raw['title'];
    return AetherForegroundWindowInfo(
      windowId: rawWindowId.toInt(),
      processId: rawPid is num ? rawPid.toInt() : null,
      isCurrentProcess: raw['isCurrentProcess'] == true,
      isManagedWindow: raw['isManagedWindow'] == true,
      managedViewId: rawViewId is num ? rawViewId.toInt() : null,
      title: rawTitle is String && rawTitle.isNotEmpty ? rawTitle : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AetherForegroundWindowInfo &&
          other.windowId == windowId &&
          other.processId == processId &&
          other.isCurrentProcess == isCurrentProcess &&
          other.isManagedWindow == isManagedWindow &&
          other.managedViewId == managedViewId &&
          other.title == title;

  @override
  int get hashCode => Object.hash(
    windowId,
    processId,
    isCurrentProcess,
    isManagedWindow,
    managedViewId,
    title,
  );

  @override
  String toString() =>
      'AetherForegroundWindowInfo(windowId: $windowId, processId: $processId, '
      'isCurrentProcess: $isCurrentProcess, isManagedWindow: $isManagedWindow, '
      'managedViewId: $managedViewId, title: $title)';
}

/// Regions are logical client coordinates. Hit probes and window size are physical pixels.
@immutable
class AetherWindowHitGeometry {
  const AetherWindowHitGeometry({
    required this.titleBarHeight,
    required this.maximizeButtonRect,
    required this.interactiveRects,
    required this.dpr,
  }) : assert(dpr > 0);
  final double titleBarHeight, dpr;
  final Rect maximizeButtonRect;
  final List<Rect> interactiveRects;
  List<double> _rect(Rect r) => [r.left, r.top, r.right, r.bottom];
  Map<String, Object> toMap() => {
    'titleBarHeight': titleBarHeight,
    'dpr': dpr,
    'maximizeButtonRect': _rect(maximizeButtonRect),
    'interactiveRects': interactiveRects.map(_rect).toList(),
  };
  AetherWindowHit hitTest(
    Offset point,
    Size size, {
    bool maximized = false,
    int? dpi,
  }) {
    final x = point.dx, y = point.dy, r = size.width - x, b = size.height - y;
    if (!size.contains(point)) return AetherWindowHit.client;
    if (!maximized) {
      final scale = dpi == null ? dpr : dpi / 96;
      final edge = math.max(5, (6 * scale).round()),
          topEdge = math.max(4, (4 * scale).round()),
          corner = math.max(10, (10 * scale).round());
      if (x < corner && y < corner) return AetherWindowHit.topLeft;
      if (r <= topEdge && y < topEdge) return AetherWindowHit.topRight;
      if (x < corner && b <= corner) return AetherWindowHit.bottomLeft;
      if (r <= corner && b <= corner) return AetherWindowHit.bottomRight;
      if (x < edge) return AetherWindowHit.left;
      if (y < topEdge) return AetherWindowHit.top;
      if (b <= edge) return AetherWindowHit.bottom;
      final rightEdge = y < titleBarHeight * dpr ? topEdge : edge;
      if (r <= rightEdge) return AetherWindowHit.right;
    }
    final p = point / dpr;
    if (maximizeButtonRect.contains(p)) return AetherWindowHit.maximizeButton;
    if (p.dy < titleBarHeight &&
        !interactiveRects.any((rect) => rect.contains(p))) {
      return AetherWindowHit.caption;
    }
    return AetherWindowHit.client;
  }
}

@immutable
class AetherWindowState {
  const AetherWindowState({
    this.maximized = false,
    this.minimized = false,
    this.fullscreen = false,
    this.alwaysOnTop = false,
    this.toolWindow = false,
    this.opacity = 1.0,
    this.active = false,
    this.maximizeHovered = false,
    this.maximizePressed = false,
    this.dpi = 96,
  });
  final bool maximized,
      minimized,
      fullscreen,
      alwaysOnTop,
      toolWindow,
      active,
      maximizeHovered,
      maximizePressed;
  final double opacity;
  final int dpi;
}

class _ChannelRouter {
  _ChannelRouter(this.channel);

  static final Map<String, _ChannelRouter> _routers = {};

  final MethodChannel channel;
  final List<AetherWindowController> _controllers = [];
  final List<AetherWindowController> _foregroundWatchers = [];

  static void register(MethodChannel channel, AetherWindowController c) {
    final router = _routers.putIfAbsent(
      channel.name,
      () => _ChannelRouter(channel),
    );
    if (!router._controllers.contains(c)) {
      router._controllers.add(c);
    }
    channel.setMethodCallHandler(router._dispatch);
  }

  static void unregister(MethodChannel channel, AetherWindowController c) {
    final router = _routers[channel.name];
    if (router == null) return;
    router._controllers.remove(c);
    if (router._controllers.isEmpty && router._foregroundWatchers.isEmpty) {
      channel.setMethodCallHandler(null);
      _routers.remove(channel.name);
    }
  }

  static bool registerForeground(
    MethodChannel channel,
    AetherWindowController c,
  ) {
    final router = _routers.putIfAbsent(
      channel.name,
      () => _ChannelRouter(channel),
    );
    final wasEmpty = router._foregroundWatchers.isEmpty;
    if (!router._foregroundWatchers.contains(c)) {
      router._foregroundWatchers.add(c);
    }
    channel.setMethodCallHandler(router._dispatch);
    return wasEmpty && router._foregroundWatchers.isNotEmpty;
  }

  static bool unregisterForeground(
    MethodChannel channel,
    AetherWindowController c,
  ) {
    final router = _routers[channel.name];
    if (router == null) return false;
    final removed = router._foregroundWatchers.remove(c);
    final becameEmpty = removed && router._foregroundWatchers.isEmpty;
    if (router._controllers.isEmpty && router._foregroundWatchers.isEmpty) {
      channel.setMethodCallHandler(null);
      _routers.remove(channel.name);
    }
    return becameEmpty;
  }

  Future<void> _dispatch(MethodCall call) async {
    if (call.method == 'foregroundWindowChanged') {
      final info = AetherForegroundWindowInfo.fromMap(call.arguments);
      if (info == null) return;
      for (final c in List<AetherWindowController>.of(_foregroundWatchers)) {
        c._handleForegroundWindowChanged(info);
      }
      return;
    }
    if (call.method != 'stateChanged') return;
    final args = call.arguments;
    if (args is! Map<Object?, Object?>) return;
    final rawId = args['viewId'];
    final int? incomingViewId = rawId is num ? rawId.toInt() : null;
    AetherWindowController? target;
    if (incomingViewId != null) {
      for (final c in _controllers) {
        if (c.viewId == incomingViewId) {
          target = c;
          break;
        }
      }
      if (target == null) {
        for (final c in _controllers) {
          if (c.viewId == null) {
            target = c;
            break;
          }
        }
      }
    } else {
      for (final c in _controllers) {
        if (c.viewId == null) {
          target = c;
          break;
        }
      }
      if (target == null && _controllers.length == 1) {
        target = _controllers.first;
      }
    }
    target?._handleStateChanged(args);
  }
}

/// One controller per managed native window/view. Multiple controllers can
/// share the same [MethodChannel] when addressed with distinct [viewId]s.
/// Inject a channel to exercise the native protocol in tests.
class AetherWindowController extends ChangeNotifier {
  AetherWindowController({
    this.viewId,
    MethodChannel? channel,
    this.onActiveChanged,
    this.onFocusLost,
    this.onForegroundWindowChanged,
  }) : _channel =
           channel ??
           (!kIsWeb &&
                   (defaultTargetPlatform == TargetPlatform.windows ||
                       defaultTargetPlatform == TargetPlatform.linux) &&
                   WidgetsFlutterBinding.ensureInitialized()
                       is WidgetsFlutterBinding
               ? const MethodChannel('aether_window')
               : null);
  final int? viewId;
  final MethodChannel? _channel;
  ValueChanged<bool>? onActiveChanged;
  VoidCallback? onFocusLost;
  ValueChanged<AetherForegroundWindowInfo>? onForegroundWindowChanged;
  AetherWindowState _state = const AetherWindowState();
  AetherWindowState get state => _state;
  AetherForegroundWindowInfo? _foregroundWindow;
  AetherForegroundWindowInfo? get foregroundWindow => _foregroundWindow;
  bool _attached = false, _disposed = false, _watchingForeground = false;
  bool get attached => _attached;
  bool get isWatchingForegroundWindow => _watchingForeground;

  Object? _windowArg() =>
      viewId == null ? null : <String, Object>{'viewId': viewId!};

  Object _valueArg(Object value) => viewId == null
      ? value
      : <String, Object>{'viewId': viewId!, 'value': value};

  void _handleStateChanged(Map<Object?, Object?> m) {
    if (_disposed) return;
    final wasActive = _state.active;
    final rawOpacity = m['opacity'];
    final nextOpacity = rawOpacity is num && rawOpacity.isFinite
        ? rawOpacity.toDouble().clamp(0.0, 1.0)
        : 1.0;
    _state = AetherWindowState(
      maximized: m['maximized'] == true,
      minimized: m['minimized'] == true,
      fullscreen: m['fullscreen'] == true,
      alwaysOnTop: m['alwaysOnTop'] == true,
      toolWindow: m['toolWindow'] == true,
      opacity: nextOpacity,
      active: m['active'] == true,
      maximizeHovered: m['maximizeHovered'] == true,
      maximizePressed: m['maximizePressed'] == true,
      dpi: (m['dpi'] as int?) ?? 96,
    );
    notifyListeners();
    if (wasActive != _state.active) {
      onActiveChanged?.call(_state.active);
      if (wasActive && !_state.active) onFocusLost?.call();
    }
  }

  void _handleForegroundWindowChanged(AetherForegroundWindowInfo info) {
    if (_disposed) return;
    _foregroundWindow = info;
    notifyListeners();
    onForegroundWindowChanged?.call(info);
  }

  Future<bool> attach() async {
    final channel = _channel;
    if (channel == null || _disposed) return false;
    if (_attached) return true;
    _ChannelRouter.register(channel, this);
    try {
      _attached =
          await channel.invokeMethod<bool>('attach', _windowArg()) ?? false;
    } on MissingPluginException {
      _attached = false;
    } on PlatformException {
      _attached = false;
    }
    if (!_attached || _disposed) {
      _ChannelRouter.unregister(channel, this);
      if (_attached) {
        _attached = false;
        try {
          await channel.invokeMethod<void>('detach', _windowArg());
        } on MissingPluginException {
          // Ignore missing plugin during teardown.
        }
      }
    } else if (onForegroundWindowChanged != null && !_watchingForeground) {
      await startForegroundWindowWatch();
    }
    return _attached;
  }

  Future<void> _send(String method, [Object? value]) async {
    if (!_attached) return;
    try {
      await _channel!.invokeMethod<void>(method, value);
    } on MissingPluginException {
      _attached = false;
    }
  }

  Future<void> detach() async {
    if (_watchingForeground) {
      await stopForegroundWindowWatch();
    }
    if (!_attached) return;
    final channel = _channel!;
    _ChannelRouter.unregister(channel, this);
    final pending = _send('detach', _windowArg());
    _attached = false;
    await pending;
  }

  Future<void> setDarkMode(bool dark) => _send('setDarkMode', _valueArg(dark));
  Future<void> setCornerPreference(AetherCornerPreference value) =>
      _send('setCornerPreference', _valueArg(value.index));
  Future<void> setBackdrop(AetherBackdrop value) =>
      _send('setBackdrop', _valueArg(value.index + 1));
  Future<void> setHitRegions(AetherWindowHitGeometry geometry) => _send(
    'setHitRegions',
    viewId == null
        ? geometry.toMap()
        : <String, Object>{...geometry.toMap(), 'viewId': viewId!},
  );
  Future<void> minimize() => _send('minimize', _windowArg());
  Future<void> toggleMaximize() => _send('toggleMaximize', _windowArg());
  Future<void> setFullScreen(bool enabled) =>
      _send('setFullScreen', _valueArg(enabled));
  Future<void> toggleFullScreen() => _send('toggleFullScreen', _windowArg());
  Future<void> setAlwaysOnTop(bool enabled) =>
      _send('setAlwaysOnTop', _valueArg(enabled));
  Future<void> setToolWindow(bool enabled) =>
      _send('setToolWindow', _valueArg(enabled));
  Future<void> setOpacity(double opacity) => _send(
    'setOpacity',
    _valueArg(opacity.isFinite ? opacity.clamp(0.0, 1.0) : 1.0),
  );
  Future<Rect?> getBounds() async {
    if (!_attached) return null;
    try {
      final raw = await _channel!.invokeMethod<Object?>(
        'getBounds',
        _windowArg(),
      );
      return _parseRect(raw);
    } on MissingPluginException {
      _attached = false;
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> setBounds(Rect bounds, {bool activate = false}) =>
      _send('setBounds', <String, Object>{
        'left': bounds.left,
        'top': bounds.top,
        'width': bounds.width,
        'height': bounds.height,
        'activate': activate,
        'viewId': ?viewId,
      });
  Future<void> setPosition(Offset origin, {bool activate = false}) =>
      _send('setPosition', <String, Object>{
        'left': origin.dx,
        'top': origin.dy,
        'activate': activate,
        'viewId': ?viewId,
      });
  Future<AetherDisplayInfo?> getScreenWorkArea() async {
    final channel = _channel;
    if (channel == null || _disposed) return null;
    try {
      final raw = await channel.invokeMethod<Object?>(
        'getScreenWorkArea',
        _windowArg(),
      );
      return AetherDisplayInfo.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<List<AetherDisplayInfo>> getDisplays() async {
    final channel = _channel;
    if (channel == null || _disposed) return const [];
    try {
      final raw = await channel.invokeMethod<Object?>('getDisplays');
      if (raw is! List<Object?>) return const [];
      return [for (final item in raw) ?AetherDisplayInfo.fromMap(item)];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<AetherForegroundWindowInfo?> getForegroundWindow() async {
    final channel = _channel;
    if (channel == null || _disposed) return null;
    try {
      final raw = await channel.invokeMethod<Object?>('getForegroundWindow');
      return AetherForegroundWindowInfo.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> startForegroundWindowWatch() async {
    final channel = _channel;
    if (channel == null || _disposed) return false;
    if (_watchingForeground) return true;
    _watchingForeground = true;
    final shouldEnableNative = _ChannelRouter.registerForeground(channel, this);
    if (!shouldEnableNative) return true;
    var ok = false;
    try {
      ok =
          await channel.invokeMethod<bool>(
            'setForegroundWindowListener',
            true,
          ) ??
          false;
    } on MissingPluginException {
      ok = false;
    } on PlatformException {
      ok = false;
    }
    if (!ok || _disposed) {
      _watchingForeground = false;
      final shouldDisable = _ChannelRouter.unregisterForeground(channel, this);
      if (ok && shouldDisable) {
        try {
          await channel.invokeMethod<void>(
            'setForegroundWindowListener',
            false,
          );
        } on MissingPluginException {
          // Ignore missing plugin during teardown.
        } on PlatformException {
          // Ignore platform errors during teardown.
        }
      }
      return false;
    }
    return true;
  }

  Future<void> stopForegroundWindowWatch() async {
    final channel = _channel;
    if (channel == null || !_watchingForeground) return;
    _watchingForeground = false;
    final shouldDisableNative = _ChannelRouter.unregisterForeground(
      channel,
      this,
    );
    if (!shouldDisableNative) return;
    try {
      await channel.invokeMethod<void>('setForegroundWindowListener', false);
    } on MissingPluginException {
      // Ignore missing plugin during teardown.
    } on PlatformException {
      // Ignore platform errors during teardown.
    }
  }

  Future<void> close() => _send('close', _windowArg());
  Future<void> startDrag() => _send('startDrag', _windowArg());
  @override
  void dispose() {
    _disposed = true;
    unawaited(stopForegroundWindowWatch());
    unawaited(detach());
    super.dispose();
  }
}
