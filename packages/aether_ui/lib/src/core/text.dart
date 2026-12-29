import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../color/palette.dart';
import '../foundation/icons.dart';
import '../theme/theme.dart';
import '../tokens/typography.dart';
import 'icon.dart';
import 'state_layer.dart';

/// An Aether text widget.
class AetherText extends StatefulWidget {
  /// Creates an [AetherText].
  const AetherText(
    this.data, {
    super.key,
    this.role = AetherTypeRole.bodyMedium,
    this.emphasized = false,
    this.tabularFigures = false,
    this.selectable = false,
    this.copyable = false,
    this.onCopied,
    this.color,
    this.colorRole,
    this.textAlign,
    this.maxLines,
  });

  /// The data configuration.
  final String data;

  /// The role configuration.
  final AetherTypeRole role;

  /// Whether emphasized is enabled.
  final bool emphasized, tabularFigures, selectable, copyable;

  /// Callback invoked when copied occurs.
  final VoidCallback? onCopied;

  /// Optional color override.
  final Color? color;

  /// Callback invoked for color role.
  final Color Function(AetherColorPalette colors)? colorRole;

  /// The text align configuration.
  final TextAlign? textAlign;

  /// The max lines configuration.
  final int? maxLines;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('data', data));
    properties.add(
      EnumProperty<AetherTypeRole>(
        'role',
        role,
        defaultValue: AetherTypeRole.bodyMedium,
      ),
    );
    properties.add(
      FlagProperty(
        'emphasized',
        value: emphasized,
        ifTrue: 'emphasized',
        defaultValue: false,
      ),
    );
    properties.add(
      FlagProperty(
        'selectable',
        value: selectable,
        ifTrue: 'selectable',
        defaultValue: false,
      ),
    );
    properties.add(
      FlagProperty(
        'copyable',
        value: copyable,
        ifTrue: 'copyable',
        defaultValue: false,
      ),
    );
    properties.add(ColorProperty('color', color, defaultValue: null));
    properties.add(IntProperty('maxLines', maxLines, defaultValue: null));
  }

  @override
  State<AetherText> createState() => _AetherTextState();
}

class _AetherTextState extends State<AetherText> {
  bool _copiedRecently = false;
  bool _hovered = false;
  bool _pressed = false;
  Timer? _resetTimer;

  void _copy() {
    unawaited(Clipboard.setData(ClipboardData(text: widget.data)));
    setState(() => _copiedRecently = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _copiedRecently = false);
    });
    widget.onCopied?.call();
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final colors = AetherTheme.colorsOf(context);
    final style = AetherTheme.typographyOf(context)
        .style(
          w.role,
          emphasized: w.emphasized,
          tabularNumbers: w.tabularFigures,
        )
        .copyWith(
          color: w.color ?? w.colorRole?.call(colors) ?? colors.onSurface,
        );
    final textWidget = w.selectable
        ? SelectableText(
            w.data,
            style: style,
            textAlign: w.textAlign,
            maxLines: w.maxLines,
          )
        : Text(
            w.data,
            style: style,
            textAlign: w.textAlign,
            maxLines: w.maxLines,
          );
    if (!w.copyable) return textWidget;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: textWidget,
          ),
        ),
        SizedBox.square(
          dimension: 20,
          child: Semantics(
            button: true,
            label: _copiedRecently ? 'Copied' : 'Copy',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() {
                _hovered = false;
                _pressed = false;
              }),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => setState(() => _pressed = true),
                onTapUp: (_) => setState(() => _pressed = false),
                onTapCancel: () => setState(() => _pressed = false),
                onTap: _copy,
                child: AetherStateLayer(
                  hovered: _hovered,
                  pressed: _pressed,
                  color: colors.onSurface,
                  borderRadius: const BorderRadius.all(Radius.circular(4)),
                  child: Center(
                    child: AetherIcon(
                      _copiedRecently
                          ? AetherIcons.check
                          : AetherIcons.contentCopy,
                      size: 13,
                      color: _copiedRecently
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
