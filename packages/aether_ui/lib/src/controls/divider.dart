part of 'controls.dart';

/// Defines the available divider alignment options.
enum AetherDividerAlignment {
  /// The start option.
  start,

  /// The center option.
  center,

  /// The end option.
  end,
}

/// An Aether divider widget.
class AetherDivider extends StatelessWidget {
  /// Creates an [AetherDivider].
  const AetherDivider({
    super.key,
    this.axis = Axis.horizontal,
    this.physicalHairline = false,
    this.insetStart = 0,
    this.insetEnd = 0,
    this.label,
    this.labelAlignment = AetherDividerAlignment.center,
    this.strong = false,
    this.tone = AetherTone.neutral,
    this.thickness,
  });

  /// The axis configuration.
  final Axis axis;

  /// Whether physical hairline is enabled.
  final bool physicalHairline, strong;

  /// The inset start configuration.
  final double insetStart, insetEnd;

  /// The thickness configuration.
  final double? thickness;

  /// Visible text label.
  final String? label;

  /// The label alignment configuration.
  final AetherDividerAlignment labelAlignment;

  /// Semantic color tone applied to this widget.
  final AetherTone tone;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      EnumProperty<Axis>('axis', axis, defaultValue: Axis.horizontal),
    );
    properties.add(StringProperty('label', label, defaultValue: null));
    properties.add(
      EnumProperty<AetherTone>('tone', tone, defaultValue: AetherTone.neutral),
    );
    properties.add(
      FlagProperty(
        'strong',
        value: strong,
        ifTrue: 'strong',
        defaultValue: false,
      ),
    );
    properties.add(DoubleProperty('thickness', thickness, defaultValue: null));
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context),
        layout = AetherTheme.layoutOf(context),
        reduceMotion = AetherTheme.motionOf(context).reduceMotion;
    final h = axis == Axis.horizontal;
    final color = tone == AetherTone.neutral
        ? (strong ? c.outline : c.outlineVariant)
        : tone.resolve(c).base;
    final width =
        thickness ??
        (physicalHairline ? layout.physicalHairline : layout.hairline);
    return AetherAnimatedColor(
      color: color,
      duration: const Duration(milliseconds: 150),
      reduceMotion: reduceMotion,
      builder: (context, animatedColor, _) => LayoutBuilder(
        builder: (context, constraints) {
          final span = h
              ? (constraints.hasBoundedWidth ? constraints.maxWidth : 120.0)
              : (constraints.hasBoundedHeight ? constraints.maxHeight : 24.0);
          final line = Expanded(
            child: Container(
              height: h ? width : null,
              width: h ? null : width,
              color: animatedColor,
            ),
          );
          return SizedBox(
            width: h ? span : null,
            height: h ? null : span,
            child: Padding(
              padding: h
                  ? EdgeInsetsDirectional.only(start: insetStart, end: insetEnd)
                  : EdgeInsets.only(top: insetStart, bottom: insetEnd),
              child: Flex(
                direction: axis,
                spacing: 10,
                children: [
                  if (label == null ||
                      labelAlignment != AetherDividerAlignment.start)
                    line,
                  if (label != null)
                    RotatedBox(
                      quarterTurns: h ? 0 : 1,
                      child: AetherText(
                        label!,
                        role: AetherTypeRole.labelSmall,
                        color: tone == AetherTone.neutral
                            ? c.onSurfaceVariant
                            : animatedColor,
                      ),
                    ),
                  if (label != null &&
                      labelAlignment != AetherDividerAlignment.end)
                    line,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
