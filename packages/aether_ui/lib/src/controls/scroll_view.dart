import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';

enum AetherScrollBarPolicy { asNeeded, alwaysOn, alwaysOff }

class AetherScrollView extends StatefulWidget {
  const AetherScrollView({
    super.key,
    required this.child,
    this.controller,
    this.horizontalController,
    this.alwaysVisible = false,
    this.showTrackOnHover = true,
    this.scrollBarTone = AetherTone.primary,
    this.showEdgeFades = false,
    this.edgeFadeColor,
    this.verticalPolicy = AetherScrollBarPolicy.asNeeded,
    this.horizontalPolicy = AetherScrollBarPolicy.asNeeded,
  });
  final Widget child;
  final ScrollController? controller, horizontalController;
  final bool alwaysVisible, showTrackOnHover, showEdgeFades;
  final AetherTone scrollBarTone;
  final Color? edgeFadeColor;
  final AetherScrollBarPolicy verticalPolicy, horizontalPolicy;
  @override
  State<AetherScrollView> createState() => _ViewState();
}

class _ViewState extends State<AetherScrollView> {
  final localV = ScrollController();
  final localH = ScrollController();
  final _vActive = ValueNotifier<bool>(false);
  final _hActive = ValueNotifier<bool>(false);
  bool _vScrollable = false;
  bool _hScrollable = false;

  ScrollController get _vCtrl => widget.controller ?? localV;
  ScrollController get _hCtrl => widget.horizontalController ?? localH;

  bool _hasScrollMetrics(ScrollController c) =>
      c.positions.length == 1 &&
      c.position.hasContentDimensions &&
      c.position.hasPixels;

  void _updateScrollable() {
    if (!mounted) return;
    final vs =
        _hasScrollMetrics(_vCtrl) && _vCtrl.position.maxScrollExtent > 0.5;
    final hs =
        _hasScrollMetrics(_hCtrl) && _hCtrl.position.maxScrollExtent > 0.5;
    if (vs != _vScrollable || hs != _hScrollable) {
      setState(() {
        _vScrollable = vs;
        _hScrollable = hs;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollable());
  }

  @override
  void dispose() {
    localV.dispose();
    localH.dispose();
    _vActive.dispose();
    _hActive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final dark = c.scheme.brightness == Brightness.dark;
    final fadeColor =
        widget.edgeFadeColor ??
        (dark ? c.surfaceContainerLow : c.surfaceContainerLowest);
    final enableH =
        widget.horizontalController != null ||
        widget.horizontalPolicy == AetherScrollBarPolicy.alwaysOn;
    final bothScrollable =
        enableH &&
        _vScrollable &&
        _hScrollable &&
        widget.verticalPolicy != AetherScrollBarPolicy.alwaysOff &&
        widget.horizontalPolicy != AetherScrollBarPolicy.alwaysOff;

    Widget content = SingleChildScrollView(
      controller: _vCtrl,
      child: widget.child,
    );
    if (enableH) {
      content = AetherScrollBar(
        controller: _hCtrl,
        axis: Axis.horizontal,
        alwaysVisible: widget.alwaysVisible,
        showTrackOnHover: widget.showTrackOnHover,
        tone: widget.scrollBarTone,
        policy: widget.horizontalPolicy,
        crossAxisActive: _vActive,
        cornerInset: bothScrollable ? 12.0 : 0.0,
        onActiveChanged: (v) => _hActive.value = v,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          controller: _hCtrl,
          child: content,
        ),
      );
    }

    final scrolled = NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _updateScrollable(),
        );
        return false;
      },
      child: AetherScrollBar(
        controller: _vCtrl,
        axis: Axis.vertical,
        alwaysVisible: widget.alwaysVisible,
        showTrackOnHover: widget.showTrackOnHover,
        tone: widget.scrollBarTone,
        policy: widget.verticalPolicy,
        crossAxisActive: enableH ? _hActive : null,
        cornerInset: bothScrollable ? 12.0 : 0.0,
        onActiveChanged: (v) => _vActive.value = v,
        child: content,
      ),
    );

    if (!widget.showEdgeFades) return scrolled;
    return Stack(
      children: [
        scrolled,
        Positioned.fill(
          child: IgnorePointer(
            child: ListenableBuilder(
              listenable: _vCtrl,
              builder: (_, _) {
                double topA = 0.0, botA = 0.0;
                if (_hasScrollMetrics(_vCtrl)) {
                  final pos = _vCtrl.position;
                  final max = pos.maxScrollExtent;
                  if (max > 0.5) {
                    final total = max + pos.viewportDimension;
                    final ramp = math.max(1.0, total * 0.04);
                    topA = (pos.pixels / ramp).clamp(0.0, 1.0);
                    botA = ((max - pos.pixels) / ramp).clamp(0.0, 1.0);
                  }
                }
                return Stack(
                  children: [
                    if (topA > 0.01)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 22,
                        child: Opacity(
                          opacity: topA,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  fadeColor,
                                  fadeColor.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (botA > 0.01)
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        height: 22,
                        child: Opacity(
                          opacity: botA,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  fadeColor.withValues(alpha: 0),
                                  fadeColor,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
