import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:material_ui/material_ui.dart';

import '../overlays/overlays.dart';
import '../theme/theme.dart';
import '../tokens/geometry.dart';
import 'title_bar.dart';

export 'title_bar.dart';
export 'window_hit_scope.dart';

enum AetherWindowResizeEdge {
  left,
  right,
  top,
  bottom,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
}

typedef AetherHitRegionsCallback = void Function(
  double titleBarHeight,
  Rect maximizeButtonRect,
  List<Rect> interactiveRects,
  double dpr,
);

/// Bind a backend through the title bar callbacks and its state listenable.
class AetherWindow extends StatelessWidget {
  const AetherWindow({
    super.key,
    required this.body,
    this.titleBar = const AetherTitleBar(),
    this.backend,
    this.titleBarBuilder,
    this.backdrop = false,
    this.frameless = true,
    this.maximized = false,
    this.showResizeHandles,
    this.onStartResize,
  });
  final Widget body;
  final AetherTitleBar titleBar;
  final Listenable? backend;
  final AetherTitleBar Function(BuildContext)? titleBarBuilder;
  final bool backdrop, frameless, maximized;
  final bool? showResizeHandles;
  final ValueChanged<AetherWindowResizeEdge>? onStartResize;

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final reduceTransparency = AetherTheme.accessibilityOf(context)
        .reduceTransparency;
    final surfaceColor = (!backdrop || reduceTransparency)
        ? c.surface
        : c.surface.withValues(alpha: 0.82);
    final touchActive =
        AetherTheme.modalityOf(context).hoverSuppressed ||
        AetherTheme.metricsOf(context).density == AetherDensity.touch;
    final compact =
        AetherTheme.layoutOf(context).sizeClass ==
        AetherWindowSizeClass.compact;
    final isNonWindowsDesktop =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.fuchsia);
    // Avoid competing with Windows native Win32 WM_NCHITTEST / Aero Snap.
    final handlesEnabled =
        frameless &&
        !maximized &&
        !touchActive &&
        !compact &&
        (showResizeHandles ?? (isNonWindowsDesktop && onStartResize != null));
    final content = AetherOverlayHost(
      child: Column(
        children: [
          if (backend == null)
            titleBarBuilder?.call(context) ?? titleBar
          else
            ListenableBuilder(
              listenable: backend!,
              builder: (context, _) =>
                  titleBarBuilder?.call(context) ?? titleBar,
            ),
          Expanded(child: body),
        ],
      ),
    );
    return Material(
      color: surfaceColor,
      child: handlesEnabled
          ? Stack(
              fit: StackFit.expand,
              children: [
                content,
                _WindowResizeOverlay(onStartResize: onStartResize),
              ],
            )
          : content,
    );
  }
}

class _WindowResizeOverlay extends StatelessWidget {
  const _WindowResizeOverlay({this.onStartResize});
  final ValueChanged<AetherWindowResizeEdge>? onStartResize;

  static const double _edge = 5.0;
  static const double _corner = 10.0;
  static const double _topRight = 5.0;
  static const double _topEdge = 3.0;

  Widget _zone(AetherWindowResizeEdge edge, MouseCursor cursor) => MouseRegion(
    cursor: cursor,
    opaque: true,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (e.buttons == kPrimaryButton) onStartResize?.call(edge);
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Positioned(
        left: 0,
        top: _corner,
        bottom: _corner,
        width: _edge,
        child: _zone(
          AetherWindowResizeEdge.left,
          SystemMouseCursors.resizeLeftRight,
        ),
      ),
      Positioned(
        right: 0,
        top: _topRight,
        bottom: _corner,
        width: _edge,
        child: _zone(
          AetherWindowResizeEdge.right,
          SystemMouseCursors.resizeLeftRight,
        ),
      ),
      Positioned(
        left: _corner,
        right: _topRight,
        top: 0,
        height: _topEdge,
        child: _zone(
          AetherWindowResizeEdge.top,
          SystemMouseCursors.resizeUpDown,
        ),
      ),
      Positioned(
        left: _corner,
        right: _corner,
        bottom: 0,
        height: _edge,
        child: _zone(
          AetherWindowResizeEdge.bottom,
          SystemMouseCursors.resizeUpDown,
        ),
      ),
      Positioned(
        left: 0,
        top: 0,
        width: _corner,
        height: _corner,
        child: _zone(
          AetherWindowResizeEdge.topLeft,
          SystemMouseCursors.resizeUpLeftDownRight,
        ),
      ),
      Positioned(
        right: 0,
        top: 0,
        width: _topRight,
        height: _topRight,
        child: _zone(
          AetherWindowResizeEdge.topRight,
          SystemMouseCursors.resizeUpRightDownLeft,
        ),
      ),
      Positioned(
        left: 0,
        bottom: 0,
        width: _corner,
        height: _corner,
        child: _zone(
          AetherWindowResizeEdge.bottomLeft,
          SystemMouseCursors.resizeUpRightDownLeft,
        ),
      ),
      Positioned(
        right: 0,
        bottom: 0,
        width: _corner,
        height: _corner,
        child: _zone(
          AetherWindowResizeEdge.bottomRight,
          SystemMouseCursors.resizeUpLeftDownRight,
        ),
      ),
    ],
  );
}
