import 'package:material_color_utilities/material_color_utilities.dart'
    show Hct;
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';

final List<Color> hctHueStops = List<Color>.unmodifiable([
  for (int i = 0; i <= 12; i++) Color(Hct.from(i * 30, 80, 60).toInt()),
]);

final List<Color> hsvHueStops = List<Color>.unmodifiable([
  for (int i = 0; i <= 12; i++) HSVColor.fromAHSV(1, i * 30, 1, 1).toColor(),
]);

String colorContrastGrade(double ratio) => ratio >= 7
    ? 'AAA'
    : ratio >= 4.5
    ? 'AA'
    : ratio >= 3
    ? 'AA Large'
    : 'Fail';

int colorSwatchIndexAt(Offset pos, double maxWidth, int cols, int count) {
  if (cols <= 0 || count == 0) return -1;
  final cellW = maxWidth / cols;
  const cellH = 38.0;
  final col = (pos.dx / cellW).floor();
  final row = (pos.dy / cellH).floor();
  if (col < 0 || col >= cols || row < 0) return -1;
  final idx = row * cols + col;
  return idx >= 0 && idx < count ? idx : -1;
}

String colorToHex(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, "0").substring(c.a == 1 ? 2 : 0).toUpperCase()}';

AetherSpringSpec colorPickerSpringSpec(double k, double z) =>
    AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: k,
      dampingRatio: z,
    );

AetherSpringSpec colorTrackPosSpec(bool dragging) => dragging
    ? colorPickerSpringSpec(1800, 0.92)
    : colorPickerSpringSpec(780, 0.68);

AetherSpringSpec colorTrackGrabSpec(bool dragging) => dragging
    ? colorPickerSpringSpec(1500, 0.62)
    : colorPickerSpringSpec(900, 0.60);

Color? parseColorHex(String text) {
  final digits = text.trim().replaceFirst(RegExp('^#'), '');
  if (!RegExp(r'^[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$').hasMatch(digits)) {
    return null;
  }
  return Color(
    int.parse(digits, radix: 16) | (digits.length == 6 ? 0xff000000 : 0),
  );
}

({double hue, double u, double v}) colorCoordsFromColor(Color color, bool hct) {
  if (hct) {
    final p = Hct.fromInt(color.toARGB32());
    return (
      hue: p.hue,
      u: (p.chroma / 120).clamp(0.0, 1.0),
      v: (p.tone / 100).clamp(0.0, 1.0),
    );
  }
  final p = HSVColor.fromColor(color);
  return (hue: p.hue, u: p.saturation, v: p.value);
}

class SwatchHoverRingPainter extends CustomPainter {
  SwatchHoverRingPainter({
    required this.hover,
    required this.color,
    required this.radius,
    required this.cellWidth,
  }) : super(repaint: hover);
  final AetherHoverIndicatorController hover;
  final Color color;
  final double radius, cellWidth;
  @override
  void paint(Canvas canvas, Size size) {
    final op = hover.opacity;
    final rect = hover.rect;
    if (op <= 0.005 || rect == null || rect.isEmpty) return;
    final chipRect = Rect.fromCenter(
      center: rect.center,
      width: 26,
      height: 26,
    ).inflate(3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(chipRect, Radius.circular(radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: color.a * op * 0.72),
    );
  }

  @override
  bool shouldRepaint(SwatchHoverRingPainter old) =>
      old.hover != hover ||
      old.color != color ||
      old.radius != radius ||
      old.cellWidth != cellWidth;
}

class ColorChannelInput extends StatefulWidget {
  const ColorChannelInput({
    super.key,
    required this.name,
    required this.value,
    required this.onEdit,
    this.onCommit,
  });
  final String name, value;
  final ValueChanged<String> onEdit;
  final VoidCallback? onCommit;
  @override
  State<ColorChannelInput> createState() => _ColorChannelInputState();
}

class _ColorChannelInputState extends State<ColorChannelInput> {
  late final text = TextEditingController(text: widget.value);
  final focus = FocusNode();
  @override
  void initState() {
    super.initState();
    focus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!focus.hasFocus) {
      widget.onCommit?.call();
      reset();
    }
  }

  void reset() {
    if (!focus.hasFocus) text.text = widget.value;
  }

  @override
  void didUpdateWidget(ColorChannelInput old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value) reset();
  }

  @override
  void dispose() {
    focus.removeListener(_onFocusChange);
    focus.dispose();
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AetherTextField(
    controller: text,
    focusNode: focus,
    semanticLabel: widget.name,
    prefix: widget.name == 'Hex' ? null : '${widget.name} ',
    size: AetherControlSize.small,
    tabularFigures: true,
    onChanged: widget.onEdit,
    onSubmitted: (_) {
      widget.onCommit?.call();
      focus.unfocus();
    },
  );
}

class ColorCheckerPainter extends CustomPainter {
  const ColorCheckerPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(Colors.white, BlendMode.srcOver);
    final paint = Paint()..color = const Color(0xffc9c9c9);
    for (int y = 0; y < size.height; y += 6) {
      for (int x = (y ~/ 6 % 2) * 6; x < size.width; x += 12) {
        canvas.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 6, 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(ColorCheckerPainter old) => false;
}

class ColorPlanePainter extends CustomPainter {
  const ColorPlanePainter(this.hue, this.hct);
  final double hue;
  final bool hct;

  static const int _hctRows = 36;
  static const int _hctCols = 8;
  static const int _cacheLimit = 16;
  static final _hctCache = <int, List<List<Color>>>{};

  static List<List<Color>> _scanlinesFor(int roundedHue) {
    final cached = _hctCache.remove(roundedHue);
    if (cached != null) {
      _hctCache[roundedHue] = cached;
      return cached;
    }
    final h = roundedHue.toDouble();
    final rows = List<List<Color>>.generate(_hctRows, (row) {
      final tone = 100.0 * (1.0 - row / (_hctRows - 1));
      return List<Color>.generate(
        _hctCols + 1,
        (col) => Color(Hct.from(h, col * (120.0 / _hctCols), tone).toInt()),
        growable: false,
      );
    }, growable: false);
    _hctCache[roundedHue] = rows;
    if (_hctCache.length > _cacheLimit) {
      _hctCache.remove(_hctCache.keys.first);
    }
    return rows;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    if (!hct) {
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = LinearGradient(
            colors: [Colors.white, HSVColor.fromAHSV(1, hue, 1, 1).toColor()],
          ).createShader(bounds),
      );
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black],
          ).createShader(bounds),
      );
      return;
    }
    // Sample the HCT gamut at fixed integer hue using cached scanline stops.
    final rows = _scanlinesFor(hue.round() % 360);
    final step = size.height / _hctRows;
    for (var r = 0; r < _hctRows; r++) {
      final y = r * step;
      final strip = Rect.fromLTWH(0, y, size.width, step + 0.5);
      canvas.drawRect(
        strip,
        Paint()..shader = LinearGradient(colors: rows[r]).createShader(strip),
      );
    }
  }

  @override
  bool shouldRepaint(ColorPlanePainter old) =>
      old.hct != hct ||
      (hct ? old.hue.round() % 360 != hue.round() % 360 : old.hue != hue);
}

class ColorDiagonalSlashPainter extends CustomPainter {
  const ColorDiagonalSlashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(2, size.height - 2),
      Offset(size.width - 2, 2),
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(ColorDiagonalSlashPainter old) => old.color != color;
}
