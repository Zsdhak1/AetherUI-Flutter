import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '_internal/overlay_primitives.dart';
import '_internal/popup_positioning.dart';

class AetherPopover extends StatelessWidget {
  const AetherPopover({
    super.key,
    required this.trigger,
    this.title,
    this.content,
    this.controller,
    this.width = 288,
    this.maxHeight = 320,
    this.contentBuilder,
    this.onChanged,
    this.onCancel,
    this.preferredEdge = AetherPopoverEdge.auto,
    this.showArrow = true,
    this.offset = 8,
    this.morphEnabled = true,
    this.dismissible = true,
    this.elevation = 2,
  });
  final AetherTriggerBuilder trigger;
  final String? title;
  final Widget? content;
  final AetherOverlayController? controller;
  final double width;
  final double maxHeight;
  final double offset;
  final int elevation;
  final WidgetBuilder? contentBuilder;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onCancel;
  final AetherPopoverEdge preferredEdge;
  final bool showArrow, morphEnabled, dismissible;
  @override
  Widget build(BuildContext context) => AetherOverlayAnchor(
    controller: controller,
    onChanged: onChanged,
    onCancel: onCancel,
    dismissible: dismissible,
    morphEnabled: morphEnabled,
    closeTimeout: morphEnabled
        ? const Duration(milliseconds: 185)
        : Duration.zero,
    layer: AetherOverlayLayer.popover,
    kind: AetherPopupKind.popover,
    builder: (context, rect, size, c) => placeOverlayPopover(
      context,
      rect,
      size,
      c,
      SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            if (title != null)
              Text(title!, style: Theme.of(context).textTheme.titleMedium),
            ?content,
            if (contentBuilder != null) Builder(builder: contentBuilder!),
          ],
        ),
      ),
      width: width,
      height: maxHeight,
      preferredEdge: preferredEdge,
      showArrow: showArrow,
      offset: offset,
      morphEnabled: morphEnabled,
      elevation: elevation,
    ),
    childBuilder: (context, handle) => trigger(context, handle.open),
  );
}

class AetherPopconfirm extends StatefulWidget {
  const AetherPopconfirm({
    super.key,
    required this.trigger,
    required this.title,
    this.description,
    this.icon = AetherIcons.warning,
    this.destructive = false,
    this.confirmLoading = false,
    this.onConfirm,
    this.onCancel,
    this.confirmText = 'Confirm',
    this.cancelText = 'Cancel',
    this.controller,
    this.preferredEdge = AetherPopoverEdge.auto,
    this.showArrow = true,
    this.offset = 8,
    this.morphEnabled = true,
  });
  final AetherTriggerBuilder trigger;
  final String title, confirmText, cancelText;
  final String? description;
  final AetherIconName icon;
  final bool destructive, confirmLoading, showArrow, morphEnabled;
  final FutureOr<void> Function()? onConfirm;
  final VoidCallback? onCancel;
  final AetherOverlayController? controller;
  final AetherPopoverEdge preferredEdge;
  final double offset;

  @override
  State<AetherPopconfirm> createState() => _PopconfirmState();
}

class _PopconfirmState extends State<AetherPopconfirm> {
  final _local = AetherOverlayController();
  bool _waiting = false;
  bool _actionHandled = false;

  void _handleDismissCancel() {
    if (_actionHandled) return;
    _actionHandled = true;
    widget.onCancel?.call();
  }

  @override
  Widget build(BuildContext context) {
    final handle = widget.controller ?? _local;
    final c = AetherTheme.colorsOf(context);
    final busy = widget.confirmLoading || _waiting;
    return AetherPopover(
      trigger: widget.trigger,
      controller: handle,
      preferredEdge: widget.preferredEdge,
      showArrow: widget.showArrow,
      offset: widget.offset,
      morphEnabled: widget.morphEnabled,
      dismissible: !busy,
      onChanged: (open) {
        if (open) _actionHandled = false;
      },
      onCancel: _handleDismissCancel,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 8,
            children: [
              AetherIcon(
                widget.icon,
                color: widget.destructive ? c.danger : c.semantic.warning.base,
              ),
              Expanded(
                child: Text(
                  widget.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          if (widget.description != null)
            Text(
              widget.description!,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          OverlayActions(
            handle,
            widget.destructive,
            widget.confirmLoading,
            widget.confirmText,
            widget.cancelText,
            widget.onConfirm,
            widget.onCancel,
            onBusyChanged: (value) {
              if (mounted && _waiting != value) {
                setState(() => _waiting = value);
              }
            },
            onWillAccept: () => _actionHandled = true,
            onWillCancel: () => _actionHandled = true,
          ),
        ],
      ),
    );
  }
}
