import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';
import '_internal/drawer_parts.dart';

enum AetherDrawerEdge { left, right, top, bottom }

/// Wraps the trigger or workspace. The overlay anchor clips the sliding
/// panel and scrim together to the route bounds, independent of trigger size.
class AetherDrawer extends StatefulWidget {
  const AetherDrawer({
    super.key,
    required this.child,
    required this.drawer,
    this.controller,
    this.right = false,
    this.edge,
    this.width = 320,
    this.height = 320,
    this.edgeSwipe = true,
    this.swipeToClose = true,
    this.dismissOnOutsideClick = true,
    this.floating = false,
    this.resizable = false,
    this.minDrawerWidth = 260,
    this.maxDrawerWidth = 640,
    this.minDrawerHeight = 200,
    this.maxDrawerHeight = 560,
    this.title,
    this.subtitle,
    this.icon,
    this.tone = AetherTone.primary,
    this.showCloseButton = true,
    this.headerExtra,
    this.footer,
  }) : assert(width > 0),
       assert(height > 0);
  final Widget child, drawer;
  final Widget? headerExtra, footer;
  final AetherOverlayController? controller;
  final bool right,
      edgeSwipe,
      swipeToClose,
      dismissOnOutsideClick,
      floating,
      resizable,
      showCloseButton;
  final AetherDrawerEdge? edge;
  final double width,
      height,
      minDrawerWidth,
      maxDrawerWidth,
      minDrawerHeight,
      maxDrawerHeight;
  final String? title, subtitle;
  final AetherIconName? icon;
  final AetherTone tone;
  @override
  State<AetherDrawer> createState() => _DrawerState();
}

class _DrawerState extends State<AetherDrawer> {
  final local = AetherOverlayController();
  final _iconPop = AetherSpringController(
    value: 1.0,
    spec: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 620,
      dampingRatio: 0.56,
    ),
  );
  final _pillExtent = AetherTimedScalar(36.0);
  final _pillOpacity = AetherTimedScalar(0.55);
  late double _extent = _isHorizontalEdge ? widget.height : widget.width;
  bool _resizeHover = false;
  bool _resizing = false;

  AetherOverlayController get handle => widget.controller ?? local;
  AetherDrawerEdge get _edge =>
      widget.edge ??
      (widget.right ? AetherDrawerEdge.right : AetherDrawerEdge.left);
  bool get _isHorizontalEdge =>
      _edge == AetherDrawerEdge.top || _edge == AetherDrawerEdge.bottom;
  double get _sign => switch (_edge) {
    AetherDrawerEdge.left || AetherDrawerEdge.top => 1.0,
    AetherDrawerEdge.right || AetherDrawerEdge.bottom => -1.0,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    _iconPop.reduceMotion = reduced;
    _pillExtent.reduceMotion = reduced;
    _pillOpacity.reduceMotion = reduced;
  }

  @override
  void didUpdateWidget(AetherDrawer old) {
    super.didUpdateWidget(old);
    if (old.width != widget.width && !_isHorizontalEdge) {
      _extent = widget.width;
    } else if (old.height != widget.height && _isHorizontalEdge) {
      _extent = widget.height;
    }
  }

  @override
  void dispose() {
    _iconPop.dispose();
    _pillExtent.dispose();
    _pillOpacity.dispose();
    super.dispose();
  }

  void _syncPill() {
    final len = _resizing ? 56.0 : (_resizeHover ? 44.0 : 36.0);
    final op = _resizing ? 0.95 : (_resizeHover ? 0.85 : 0.55);
    _pillExtent.animateTo(
      len,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
    );
    _pillOpacity.animateTo(
      op,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
    );
  }

  BorderRadius _drawerRadius(AetherShapeTokens shapes) {
    final r = shapes.lg;
    if (widget.floating) return BorderRadius.circular(r);
    return switch (_edge) {
      AetherDrawerEdge.left => BorderRadius.horizontal(
        right: Radius.circular(r),
      ),
      AetherDrawerEdge.right => BorderRadius.horizontal(
        left: Radius.circular(r),
      ),
      AetherDrawerEdge.top => BorderRadius.vertical(bottom: Radius.circular(r)),
      AetherDrawerEdge.bottom => BorderRadius.vertical(top: Radius.circular(r)),
    };
  }

  Widget _buildHeader(
    BuildContext context,
    AetherColorPalette c,
    AetherOverlayController control,
  ) {
    final hasTitle = widget.title?.isNotEmpty ?? false;
    final hasSubtitle = widget.subtitle?.isNotEmpty ?? false;
    final hasIcon = widget.icon != null;
    final hasExtra = widget.headerExtra != null;
    if (!hasTitle && !hasSubtitle && !hasIcon && !hasExtra) {
      return const SizedBox.shrink();
    }
    final toneGroup = widget.tone == AetherTone.neutral
        ? AetherColorGroup(
            c.outlineVariant,
            c.onSurface,
            c.surfaceContainerHighest,
            c.onSurface,
          )
        : widget.tone.resolve(c);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            spacing: 12,
            children: [
              if (hasIcon)
                ListenableBuilder(
                  listenable: _iconPop,
                  builder: (_, child) =>
                      Transform.scale(scale: _iconPop.value, child: child),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: toneGroup.container,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: AetherIcon(
                      widget.icon,
                      size: 19,
                      color: toneGroup.onContainer,
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasTitle)
                      Text(
                        widget.title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(color: c.onSurface),
                      ),
                    if (hasSubtitle)
                      Text(
                        widget.subtitle!,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: c.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              ?widget.headerExtra,
              if (widget.showCloseButton)
                AetherIconButton(
                  icon: AetherIcons.close,
                  semanticLabel: 'Close drawer',
                  size: AetherControlSize.small,
                  variant: AetherIconButtonVariant.standard,
                  onPressed: control.close,
                ),
            ],
          ),
        ),
        const AetherDivider(),
      ],
    );
  }

  @override
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final line = AetherTheme.layoutOf(context).hairline;
    final dark = c.scheme.brightness == Brightness.dark;
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    final accent = widget.tone == AetherTone.neutral
        ? c.outlineVariant
        : widget.tone.resolve(c).base;

    return AetherOverlayAnchor(
      controller: handle,
      layer: AetherOverlayLayer.drawer,
      modal: true,
      dismissOnOutsideClick: widget.dismissOnOutsideClick,
      transitionDurations: (
        enter: const Duration(milliseconds: 280),
        exit: const Duration(milliseconds: 185),
      ),
      transitionCurves: (enter: Curves.easeOutQuint, exit: Curves.easeInCubic),
      onChanged: (open) {
        if (open) {
          if (reduced) {
            _iconPop.snapTo(1.0);
          } else {
            _iconPop
              ..snapTo(0.60)
              ..animateTo(1.0);
          }
        }
      },
      builder: (context, _, size, control) {
        final maxSpan = _isHorizontalEdge
            ? math.min(
                widget.maxDrawerHeight,
                math.max(widget.minDrawerHeight, size.height - 64),
              )
            : math.min(
                widget.maxDrawerWidth,
                math.max(widget.minDrawerWidth, size.width - 64),
              );
        final minSpan = _isHorizontalEdge
            ? widget.minDrawerHeight
            : widget.minDrawerWidth;
        final span = widget.resizable
            ? _extent.clamp(minSpan, maxSpan)
            : math.min(
                _isHorizontalEdge ? size.height : size.width,
                _isHorizontalEdge ? widget.height : widget.width,
              );
        final inset = widget.floating ? 12.0 : 0.0;
        return DrawerOverlayPanel(
          edge: _edge,
          isHorizontalEdge: _isHorizontalEdge,
          sign: _sign,
          floating: widget.floating,
          reduced: reduced,
          resizing: _resizing,
          canSwipeClose: widget.swipeToClose && !_resizeHover && !_resizing,
          width: _isHorizontalEdge ? size.width : span,
          height: _isHorizontalEdge ? span : size.height,
          inset: inset,
          span: span,
          radius: _drawerRadius(shapes),
          accent: accent,
          line: line,
          dark: dark,
          colors: c,
          control: control,
          header: _buildHeader(context, c, control),
          drawer: widget.drawer,
          footer: widget.footer,
          resizeHandle: widget.resizable
              ? DrawerResizeHandle(
                  edge: _edge,
                  isHorizontalEdge: _isHorizontalEdge,
                  resizing: _resizing,
                  resizeHover: _resizeHover,
                  accent: accent,
                  outlineVariant: c.outlineVariant,
                  pillExtent: _pillExtent,
                  pillOpacity: _pillOpacity,
                  onHoverChanged: (hover) {
                    _resizeHover = hover;
                    _syncPill();
                  },
                  onResizeStart: () {
                    setState(() => _resizing = true);
                    _syncPill();
                  },
                  onResizeDelta: (delta) => setState(
                    () => _extent = (_extent + delta).clamp(minSpan, maxSpan),
                  ),
                  onResizeEnd: () {
                    setState(() => _resizing = false);
                    _syncPill();
                  },
                )
              : null,
        );
      },
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          if (widget.edgeSwipe)
            DrawerEdgeSwipeZone(
              edge: _edge,
              isHorizontalEdge: _isHorizontalEdge,
              sign: _sign,
              extent: _extent,
              handle: handle,
            ),
        ],
      ),
    );
  }
}
