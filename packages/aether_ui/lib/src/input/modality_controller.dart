import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

import 'modality.dart';

/// Feed real pointer events from the theme boundary. Never infer modality
/// from region enter/exit, which also fire after layout changes.
class AetherInputModalityController extends ChangeNotifier {
  /// Creates an [AetherInputModalityController].
  AetherInputModalityController({
    AetherInputModality initial = AetherInputModality.mouse,
    this.autoDensityOnTouch = false,
  }) : _modality = initial;

  /// Whether auto density on touch is enabled.
  final bool autoDensityOnTouch;
  AetherInputModality _modality;

  /// The modality value.
  AetherInputModality get modality => _modality;

  /// Whether hover suppressed is active.
  bool get hoverSuppressed => modality.hoverSuppressed;

  /// The drag threshold value.
  double get dragThreshold => modality.dragThreshold;
  final _keyboard = ValueNotifier(false);
  Offset? _touchPosition;
  Duration _touchTime = Duration.zero;

  /// The keyboard highlight value.
  ValueListenable<bool> get keyboardHighlight => _keyboard;

  /// Performs handle keyboard.
  void handleKeyboard() => _keyboard.value = true;

  @override
  void dispose() {
    _keyboard.dispose();
    super.dispose();
  }

  /// Performs handle pointer.
  void handlePointer(PointerEvent event) {
    if (event.kind == PointerDeviceKind.touch && !event.synthesized) {
      _touchPosition = event.position;
      _touchTime = event.timeStamp;
    }
    if (event.synthesized ||
        !(event is PointerHoverEvent ||
            event is PointerMoveEvent ||
            event is PointerDownEvent ||
            event is PointerSignalEvent ||
            event is PointerPanZoomStartEvent)) {
      return;
    }
    // Some embedders deliver an unmarked compatibility click at the touch
    // position. A mouse moving elsewhere must be usable immediately.
    if (hoverSuppressed &&
        event.kind == PointerDeviceKind.mouse &&
        event is! PointerSignalEvent &&
        _touchPosition != null &&
        event.timeStamp > Duration.zero) {
      final elapsed = event.timeStamp - _touchTime;
      if (!elapsed.isNegative &&
          elapsed <= const Duration(milliseconds: 300) &&
          (event.position - _touchPosition!).distanceSquared <= 4) {
        return;
      }
    }
    if (event is PointerDownEvent) _keyboard.value = false;
    final next = switch (event.kind) {
      PointerDeviceKind.stylus ||
      PointerDeviceKind.invertedStylus => AetherInputModality.pen,
      PointerDeviceKind.touch => AetherInputModality.touch,
      PointerDeviceKind.trackpad ||
      PointerDeviceKind.mouse => AetherInputModality.mouse,
      PointerDeviceKind.unknown => null,
    };
    if (next == null || next == modality) return;
    _modality = next;
    notifyListeners();
  }
}
