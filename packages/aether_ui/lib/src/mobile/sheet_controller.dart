import 'package:flutter/foundation.dart';

enum AetherSheetDetent { peek, half, full }

typedef AetherSheetDetentRatios = ({double peek, double half, double full});

/// Programmatic controller for [AetherBottomSheet], [AetherPersistentBottomSheet],
/// and [showAetherBottomSheet].
class AetherSheetController extends ChangeNotifier {
  AetherSheetController({
    AetherSheetDetent initialDetent = AetherSheetDetent.half,
  }) : _currentDetent = initialDetent;

  AetherSheetDetent _currentDetent;
  void Function(AetherSheetDetent detent, bool animate)? _onMove;
  VoidCallback? _onClose;

  AetherSheetDetent get currentDetent => _currentDetent;
  bool get isAttached => _onMove != null;

  void _attach({
    required void Function(AetherSheetDetent detent, bool animate) onMove,
    required VoidCallback onClose,
  }) {
    _onMove = onMove;
    _onClose = onClose;
  }

  void _detach() {
    _onMove = null;
    _onClose = null;
  }

  void _syncDetent(AetherSheetDetent next) {
    if (_currentDetent == next) return;
    _currentDetent = next;
    notifyListeners();
  }

  void animateTo(AetherSheetDetent detent) {
    final changed = _currentDetent != detent;
    _currentDetent = detent;
    _onMove?.call(detent, true);
    if (changed) notifyListeners();
  }

  void jumpTo(AetherSheetDetent detent) {
    final changed = _currentDetent != detent;
    _currentDetent = detent;
    _onMove?.call(detent, false);
    if (changed) notifyListeners();
  }

  void close() => _onClose?.call();
}

void attachSheetController(
  AetherSheetController controller, {
  required void Function(AetherSheetDetent detent, bool animate) onMove,
  required VoidCallback onClose,
}) => controller._attach(onMove: onMove, onClose: onClose);

void detachSheetController(AetherSheetController controller) =>
    controller._detach();

void syncSheetControllerDetent(
  AetherSheetController controller,
  AetherSheetDetent next,
) => controller._syncDetent(next);
