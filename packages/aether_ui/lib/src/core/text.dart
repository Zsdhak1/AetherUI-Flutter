import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../color/palette.dart';
import '../foundation/icons.dart';
import '../foundation/localizations.dart';
import '../interaction/interactive_surface.dart';
import '../theme/theme.dart';
import '../tokens/typography.dart';
import 'focus_ring.dart';
import 'icon.dart';
import 'state_layer.dart';
import 'touch_hit_area.dart';

class AetherText extends StatefulWidget {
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

  final String data;
  final AetherTypeRole role;
  final bool emphasized, tabularFigures, selectable, copyable;
  final VoidCallback? onCopied;
  final Color? color;
  final Color Function(AetherColorPalette colors)? colorRole;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  State<AetherText> createState() => _AetherTextState();
}

class _AetherTextState extends State<AetherText> {
  bool _copiedRecently = false;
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
    return AetherTouchHitArea(
      minHitSize: 24,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: textWidget,
            ),
          ),
          AetherTouchHitArea(
            minHitSize: 24,
            child: Semantics(
              button: true,
              label: _copiedRecently
                  ? AetherLocalizations.of(context).copiedLabel
                  : AetherLocalizations.of(context).copyLabel,
              child: SizedBox.square(
                dimension: 20,
                child: AetherInteractiveSurface(
                  activate: _copy,
                  excludeFromSemantics: true,
                  builder: (hovered, pressed, focused) => AetherFocusRing(
                    focused: focused,
                    borderRadius: const BorderRadius.all(Radius.circular(4)),
                    child: AetherStateLayer(
                      hovered: hovered,
                      pressed: pressed,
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
          ),
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}
