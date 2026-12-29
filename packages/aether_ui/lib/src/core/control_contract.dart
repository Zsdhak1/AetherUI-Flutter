import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';

/// Resolves the effective enabled state of an interactive control by combining
/// the explicit [enabled] flag with whether an interaction callback is bound.
bool resolveAetherControlEnabled({
  required bool enabled,
  bool hasCallback = true,
}) => enabled && hasCallback;

/// Resolves the semantic label for an interactive control, preferring an
/// explicit [semanticLabel] and falling back to [fallback] when omitted.
String? resolveAetherSemanticLabel(String? semanticLabel, {String? fallback}) =>
    semanticLabel ?? fallback;

/// Wraps [child] in an [AetherTooltip] only when [tooltip] is non-null,
/// matching the existing [AetherIconButton] pattern.
Widget wrapAetherControlTooltip({
  required Widget child,
  String? tooltip,
  String? shortcut,
}) {
  if (tooltip == null) return child;
  return AetherTooltip(message: tooltip, shortcut: shortcut, child: child);
}

/// Manages an owned-versus-external [FocusNode] lifecycle for interactive
/// controls.
///
/// Allocates an internal [FocusNode] only when [external] is `null`, and
/// disposes only internally owned nodes so caller-owned nodes are never
/// disposed by the control.
class AetherFocusNodeOwner {
  AetherFocusNodeOwner({
    this._external,
    this._debugLabel,
    this._onKeyEvent,
    this._onFocusChanged,
  }) {
    _attach(node);
  }

  FocusNode? _external;
  FocusNode? _owned;
  final String? _debugLabel;
  final FocusOnKeyEventCallback? _onKeyEvent;
  final VoidCallback? _onFocusChanged;

  FocusOnKeyEventCallback? _previousExternalOnKeyEvent;
  FocusOnKeyEventCallback? _installedKeyWrapper;

  /// The active [FocusNode] (caller-owned if supplied, otherwise internally
  /// allocated).
  FocusNode get node {
    if (_external != null) return _external!;
    return _owned ??= FocusNode(
      debugLabel: _debugLabel,
      onKeyEvent: _onKeyEvent,
    );
  }

  /// Whether the active [FocusNode] is owned by the caller.
  bool get isExternal => _external != null;

  /// Updates the external [FocusNode] reference (call from `didUpdateWidget`).
  void update(FocusNode? nextExternal) {
    if (identical(_external, nextExternal)) return;
    final previous = _external ?? _owned;
    if (previous != null) _detach(previous, wasExternal: _external != null);
    _external = nextExternal;
    if (_external != null) {
      _owned?.dispose();
      _owned = null;
    }
    _attach(node);
  }

  void _attach(FocusNode target) {
    if (_onFocusChanged != null) {
      target.addListener(_onFocusChanged);
    }
    if (_external != null && _onKeyEvent != null) {
      final prev = target.onKeyEvent;
      _previousExternalOnKeyEvent = prev;
      KeyEventResult wrapper(FocusNode node, KeyEvent event) {
        final result = _onKeyEvent(node, event);
        if (result != KeyEventResult.ignored) return result;
        return prev?.call(node, event) ?? KeyEventResult.ignored;
      }

      _installedKeyWrapper = wrapper;
      target.onKeyEvent = wrapper;
    }
  }

  void _detach(FocusNode target, {required bool wasExternal}) {
    if (_onFocusChanged != null) {
      target.removeListener(_onFocusChanged);
    }
    if (wasExternal &&
        _installedKeyWrapper != null &&
        identical(target.onKeyEvent, _installedKeyWrapper)) {
      target.onKeyEvent = _previousExternalOnKeyEvent;
    }
    _previousExternalOnKeyEvent = null;
    _installedKeyWrapper = null;
  }

  /// Detaches listeners and disposes the internally owned [FocusNode], if any.
  /// Never disposes a caller-owned [FocusNode].
  void dispose() {
    final current = _external ?? _owned;
    if (current != null) _detach(current, wasExternal: _external != null);
    _owned?.dispose();
    _owned = null;
  }
}
