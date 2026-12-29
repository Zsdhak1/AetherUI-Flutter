import 'package:material_color_utilities/material_color_utilities.dart'
    show Hct;
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '_internal/color_picker_painters.dart';
import '_internal/color_picker_parts.dart';

export 'color_well.dart';

enum AetherColorSpace { hsv, hct, rgb }

class AetherColorPicker extends StatefulWidget {
  static const List<Color> defaultSwatches = [
    Color(0xff2563eb),
    Color(0xff6846db),
    Color(0xffc72a87),
    Color(0xffe34941),
    Color(0xffef9321),
    Color(0xff138860),
    Color(0xff172133),
    Color(0xffffffff),
  ];

  const AetherColorPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.onCommit,
    this.alphaEnabled = true,
    this.referenceBackground,
    this.initialSpace = AetherColorSpace.hsv,
    this.swatches = defaultSwatches,
    this.showSliders = true,
  });
  final Color value;
  final ValueChanged<Color> onChanged;
  final ValueChanged<Color>? onCommit;
  final bool alphaEnabled, showSliders;
  final Color? referenceBackground;
  final AetherColorSpace initialSpace;
  final List<Color> swatches;
  @override
  State<AetherColorPicker> createState() => _Picker();
}

class _Picker extends State<AetherColorPicker> {
  late AetherColorSpace space = widget.initialSpace;
  late Color color;
  late double hue, u, v;
  bool get hct => space == AetherColorSpace.hct;

  bool _canvasDragging = false,
      _hueDragging = false,
      _alphaDragging = false,
      _swatchDragging = false,
      _hexInvalid = false,
      _surfaceDirty = false,
      _swatchDirty = false,
      _textDirty = false,
      _sliderDragging = false,
      _sliderDirty = false;
  int _pressedSwatchIdx = -1;

  Color _normalize(Color c) => widget.alphaEnabled ? c : c.withValues(alpha: 1);

  void _commitIf(bool dirty) {
    if (dirty) widget.onCommit?.call(color);
  }

  void _commitTextEdit() {
    final dirty = _textDirty;
    _textDirty = false;
    _commitIf(dirty);
  }

  void _finishTextEdit() {
    // Focus loss is deferred. Commit before the pointer changes color.
    final focus = FocusManager.instance.primaryFocus;
    if (focus?.context?.findAncestorStateOfType<_Picker>() == this) {
      focus?.unfocus();
    }
    _commitTextEdit();
  }

  late final _canvasX = AetherSpringController(
    spec: colorPickerSpringSpec(780, 0.68),
  );
  late final _canvasY = AetherSpringController(
    spec: colorPickerSpringSpec(780, 0.68),
  );
  late final _canvasGrab = AetherSpringController(
    spec: colorPickerSpringSpec(900, 0.60),
  );
  late final _canvasPreview = AetherSpringController(
    spec: colorPickerSpringSpec(1200, 0.85),
  );
  late final _huePos = AetherSpringController(
    spec: colorPickerSpringSpec(780, 0.68),
  );
  late final _hueGrab = AetherSpringController(
    spec: colorPickerSpringSpec(900, 0.60),
  );
  late final _alphaPos = AetherSpringController(
    spec: colorPickerSpringSpec(780, 0.68),
  );
  late final _alphaGrab = AetherSpringController(
    spec: colorPickerSpringSpec(900, 0.60),
  );
  late final _swatchGrab = AetherSpringController(
    spec: colorPickerSpringSpec(950, 0.64),
  );
  late final _swatchHover = AetherHoverIndicatorController(
    hideOnSelected: true,
    geometrySpec: colorPickerSpringSpec(680, 0.72),
    opacitySpec: colorPickerSpringSpec(1400, 0.90),
  );
  final _hexController = AetherTextFieldController();
  final _hexFocus = FocusNode();

  List<AetherSpringController> get _springs => [
    _canvasX,
    _canvasY,
    _canvasGrab,
    _canvasPreview,
    _huePos,
    _hueGrab,
    _alphaPos,
    _alphaGrab,
    _swatchGrab,
  ];

  @override
  void initState() {
    super.initState();
    sync(widget.value);
    _canvasX.snapTo(u);
    _canvasY.snapTo(1 - v);
    _huePos.snapTo(hue / 360);
    _alphaPos.snapTo(color.a);
    _hexController.text = colorToHex(color);
    _hexFocus.addListener(_onHexFocusChange);
  }

  void _onHexFocusChange() {
    if (!_hexFocus.hasFocus) {
      _commitTextEdit();
      setState(() => _hexInvalid = false);
      _hexController.text = colorToHex(color);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    for (final s in _springs) {
      s.reduceMotion = reduce;
    }
    _swatchHover.reduceMotion = reduce;
  }

  @override
  void didUpdateWidget(AetherColorPicker old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value && widget.value != color ||
        old.alphaEnabled != widget.alphaEnabled) {
      sync(widget.value);
      _animateThumbs();
      if (!_hexFocus.hasFocus) _hexController.text = colorToHex(color);
    }
  }

  @override
  void dispose() {
    _hexFocus.removeListener(_onHexFocusChange);
    _hexFocus.dispose();
    _hexController.dispose();
    _swatchHover.dispose();
    for (final s in _springs) {
      s.dispose();
    }
    super.dispose();
  }

  void sync(Color c) {
    color = widget.alphaEnabled ? c : c.withValues(alpha: 1);
    final coords = colorCoordsFromColor(color, hct);
    hue = coords.hue;
    u = coords.u;
    v = coords.v;
  }

  void _animateThumbs() {
    _canvasX.updateSpec(colorTrackPosSpec(_canvasDragging));
    _canvasY.updateSpec(colorTrackPosSpec(_canvasDragging));
    _huePos.updateSpec(colorTrackPosSpec(_hueDragging));
    _alphaPos.updateSpec(colorTrackPosSpec(_alphaDragging));
    _canvasX.animateTo(u.clamp(0.0, 1.0));
    _canvasY.animateTo((1 - v).clamp(0.0, 1.0));
    _huePos.animateTo((hue / 360).clamp(0.0, 1.0));
    _alphaPos.animateTo(color.a.clamp(0.0, 1.0));
  }

  void _setCanvasDrag(bool active) {
    if (_canvasDragging == active) return;
    _canvasDragging = active;
    _canvasGrab.updateSpec(colorTrackGrabSpec(active));
    _canvasGrab.animateTo(active ? 1.0 : 0.0);
    _canvasPreview.updateSpec(
      active
          ? colorPickerSpringSpec(920, 0.64)
          : colorPickerSpringSpec(1200, 0.85),
    );
    _canvasPreview.animateTo(active ? 1.0 : 0.0);
    _canvasX.updateSpec(colorTrackPosSpec(active));
    _canvasY.updateSpec(colorTrackPosSpec(active));
  }

  void _applyTrackDrag(
    bool active,
    AetherSpringController grab,
    AetherSpringController pos,
  ) {
    grab.updateSpec(colorTrackGrabSpec(active));
    grab.animateTo(active ? 1.0 : 0.0);
    pos.updateSpec(colorTrackPosSpec(active));
  }

  void _setHueDrag(bool active) {
    if (_hueDragging == active) return;
    _hueDragging = active;
    _applyTrackDrag(active, _hueGrab, _huePos);
  }

  void _setAlphaDrag(bool active) {
    if (_alphaDragging == active) return;
    _alphaDragging = active;
    _applyTrackDrag(active, _alphaGrab, _alphaPos);
  }

  void _setSwatchDrag(bool active) {
    if (_swatchDragging == active) return;
    _swatchDragging = active;
    _swatchHover.setDragging(active);
    _swatchGrab.updateSpec(
      active
          ? colorPickerSpringSpec(1600, 0.66)
          : colorPickerSpringSpec(950, 0.64),
    );
    _swatchGrab.animateTo(active ? 1.0 : 0.0);
  }

  void emit(Color c, {bool updateHexField = true}) {
    setState(() {
      sync(c);
      _hexInvalid = false;
    });
    _animateThumbs();
    if (updateHexField && !_hexFocus.hasFocus) {
      _hexController.text = colorToHex(color);
    }
    widget.onChanged(color);
  }

  void adjust(double h, double s, double t) {
    final prev = color;
    setState(() {
      hue = h;
      u = s;
      v = t;
      color = hct
          ? Color(Hct.from(h, s * 120, t * 100).toInt())
                .withValues(alpha: color.a)
          : HSVColor.fromAHSV(color.a, h, s, t).toColor();
      _hexInvalid = false;
    });
    if ((_canvasDragging || _hueDragging) && color != prev) {
      _surfaceDirty = true;
    }
    _animateThumbs();
    if (!_hexFocus.hasFocus) _hexController.text = colorToHex(color);
    widget.onChanged(color);
  }

  void edit(int i, String text) {
    final n = double.tryParse(text);
    if (n == null || !n.isFinite || n < 0) return;
    if (space == AetherColorSpace.rgb) {
      if (n > 255) return;
      emit(
        Color.fromARGB(
          (color.a * 255).round(),
          i == 0 ? n.round() : (color.r * 255).round(),
          i == 1 ? n.round() : (color.g * 255).round(),
          i == 2 ? n.round() : (color.b * 255).round(),
        ),
      );
    } else {
      final max = i == 0
          ? 360
          : i == 1 && hct
          ? 120
          : 100;
      if (n > max) return;
      adjust(i == 0 ? n : hue, i == 1 ? n / max : u, i == 2 ? n / 100 : v);
    }
  }

  void hex(String text) {
    final parsed = parseColorHex(text);
    if (parsed == null) {
      setState(() => _hexInvalid = true);
      return;
    }
    final prev = color;
    emit(parsed, updateHexField: false);
    if (color != prev) _textDirty = true;
  }

  void _submitHex(String text) {
    if (parseColorHex(text) == null) {
      setState(() => _hexInvalid = true);
      _hexController.shake();
      return;
    }
    hex(text);
    _commitTextEdit();
    _hexFocus.unfocus();
  }

  Widget _surface(
    String name,
    double height,
    AetherSpringController xSpring,
    AetherSpringController? ySpring,
    AetherSpringController grabSpring,
    bool isDragging,
    ValueChanged<bool> setDrag,
    Widget fill,
    void Function(double, double) set, {
    bool isCanvas = false,
  }) => ColorSurfaceTrack(
    name: name,
    height: height,
    xSpring: xSpring,
    ySpring: ySpring,
    grabSpring: grabSpring,
    canvasPreview: _canvasPreview,
    isDragging: isDragging,
    isCanvas: isCanvas,
    hct: hct,
    hue: hue,
    color: color,
    fill: fill,
    onPointerDownStart: () {
      _finishTextEdit();
      _surfaceDirty = false;
      setDrag(true);
    },
    onMove: set,
    onPointerUpEnd: () {
      setDrag(false);
      final dirty = _surfaceDirty;
      _surfaceDirty = false;
      _commitIf(dirty);
    },
    onPointerCancelEnd: () {
      setDrag(false);
      _surfaceDirty = false;
    },
  );

  bool _isSwatchActive(int i) =>
      i >= 0 &&
      i < widget.swatches.length &&
      _normalize(widget.swatches[i]) == color;

  void _onSwatchPointerDown(int idx) {
    setState(() => _pressedSwatchIdx = idx);
    if (idx < 0) return;
    _finishTextEdit();
    _swatchDirty = false;
    _setSwatchDrag(true);
    final next = _normalize(widget.swatches[idx]);
    if (next != color) {
      _swatchDirty = true;
      emit(next);
    }
  }

  void _onSwatchPointerMove(int idx) {
    if (!_swatchDragging || idx < 0) return;
    if (_pressedSwatchIdx != idx) {
      setState(() => _pressedSwatchIdx = idx);
    }
    final next = _normalize(widget.swatches[idx]);
    if (next != color) {
      _swatchDirty = true;
      emit(next);
    }
  }

  void _onSwatchPointerUp() {
    _setSwatchDrag(false);
    if (_pressedSwatchIdx != -1) setState(() => _pressedSwatchIdx = -1);
    final dirty = _swatchDirty;
    _swatchDirty = false;
    _commitIf(dirty);
  }

  void _onSwatchPointerCancel() {
    _setSwatchDrag(false);
    _swatchDirty = false;
    if (_pressedSwatchIdx != -1) setState(() => _pressedSwatchIdx = -1);
  }

  void _onAlphaChanged(double x, double _) {
    final prev = color;
    setState(() {
      color = color.withValues(alpha: x);
      _hexInvalid = false;
    });
    if (color != prev) _surfaceDirty = true;
    _animateThumbs();
    if (!_hexFocus.hasFocus) _hexController.text = colorToHex(color);
    widget.onChanged(color);
  }

  void _onChannelEdit(int i, String s) {
    final prev = color;
    edit(i, s);
    if (color != prev) _textDirty = true;
  }

  void _onSliderStart() {
    _commitTextEdit();
    _sliderDragging = true;
    _sliderDirty = false;
  }

  void _onSliderChanged(int i, double val) {
    final prev = color;
    edit(i, val.round().toString());
    if (color == prev) return;
    if (_sliderDragging) {
      _sliderDirty = true;
    } else {
      _commitIf(true);
    }
  }

  void _onSliderEnd() {
    _sliderDragging = false;
    final dirty = _sliderDirty;
    _sliderDirty = false;
    _commitIf(dirty);
  }

  void _onSwatchTap(Color normalized) {
    _finishTextEdit();
    if (normalized != color) {
      emit(normalized);
      _commitIf(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final ratio = AetherColorMath.contrastRatio(
      color,
      widget.referenceBackground ?? c.surface,
    );
    final grade = colorContrastGrade(ratio);
    final channels = space == AetherColorSpace.rgb
        ? [color.r * 255, color.g * 255, color.b * 255]
        : [hue, u * (hct ? 120 : 100), v * 100];
    final maxes = space == AetherColorSpace.rgb
        ? [255.0, 255.0, 255.0]
        : [360.0, hct ? 120.0 : 100.0, 100.0];
    final labels = space.name.toUpperCase();

    return SizedBox(
      width: 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          AetherSegmentedControl<AetherColorSpace>(
            segments: [
              for (final s in AetherColorSpace.values)
                AetherSegment(value: s, label: s.name.toUpperCase()),
            ],
            value: space,
            onChanged: (s) => setState(() {
              space = s;
              sync(color);
              _animateThumbs();
            }),
          ),
          _surface(
            'Plane',
            144,
            _canvasX,
            _canvasY,
            _canvasGrab,
            _canvasDragging,
            _setCanvasDrag,
            CustomPaint(painter: ColorPlanePainter(hue, hct)),
            (x, y) => adjust(hue, x, 1 - y),
            isCanvas: true,
          ),
          _surface(
            'Hue',
            16,
            _huePos,
            null,
            _hueGrab,
            _hueDragging,
            _setHueDrag,
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: hct ? hctHueStops : hsvHueStops,
                ),
              ),
            ),
            (x, _) => adjust(x * 360, u, v),
          ),
          if (widget.alphaEnabled)
            _surface(
              'Alpha',
              16,
              _alphaPos,
              null,
              _alphaGrab,
              _alphaDragging,
              _setAlphaDrag,
              CustomPaint(
                painter: const ColorCheckerPainter(),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        color.withValues(alpha: 0),
                        color.withValues(alpha: 1),
                      ],
                    ),
                  ),
                ),
              ),
              _onAlphaChanged,
            ),
          ColorChannelSection(
            showSliders: widget.showSliders,
            labels: labels,
            channels: channels,
            maxes: maxes,
            hexController: _hexController,
            hexFocus: _hexFocus,
            hexInvalid: _hexInvalid,
            ratio: ratio,
            grade: grade,
            onChannelEdit: _onChannelEdit,
            onChannelCommit: _commitTextEdit,
            onSliderStart: _onSliderStart,
            onSliderChanged: _onSliderChanged,
            onSliderEnd: _onSliderEnd,
            onHexChanged: hex,
            onHexSubmitted: _submitHex,
          ),
          if (widget.swatches.isNotEmpty)
            ColorSwatchGrid(
              swatches: widget.swatches,
              color: color,
              pressedSwatchIdx: _pressedSwatchIdx,
              swatchHover: _swatchHover,
              swatchGrab: _swatchGrab,
              normalize: _normalize,
              isSwatchActive: _isSwatchActive,
              swatchIndexAt: (pos, w, cols) =>
                  colorSwatchIndexAt(pos, w, cols, widget.swatches.length),
              onSwatchPointerDown: _onSwatchPointerDown,
              onSwatchPointerMove: _onSwatchPointerMove,
              onSwatchPointerUp: _onSwatchPointerUp,
              onSwatchPointerCancel: _onSwatchPointerCancel,
              onSwatchTap: _onSwatchTap,
            ),
        ],
      ),
    );
  }
}
