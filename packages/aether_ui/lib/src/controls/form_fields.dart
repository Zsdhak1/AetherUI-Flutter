part of 'controls.dart';

abstract class _AetherStyledFormField<T> extends FormField<T> {
  const _AetherStyledFormField({
    super.key,
    required super.builder,
    super.onSaved,
    super.validator,
    super.initialValue,
    super.enabled = true,
    super.autovalidateMode,
    super.restorationId,
    this.errorText,
    this.warning,
    this.success,
    this.shakeOnError = true,
  });

  final String? errorText, warning, success;
  final bool shakeOnError;

  @override
  FormFieldState<T> createState() => _AetherStyledFormFieldState<T>();
}

class _AetherStyledFormFieldState<T> extends FormFieldState<T> {
  final _shake = AetherShakeController(style: AetherShakeStyle.standard);
  final _statusSpring = AetherSpringController(
    value: 1.0,
    spec: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 820,
      dampingRatio: 0.52,
    ),
  );
  int _lastStatusKind = 0;
  bool _statusInit = false;
  bool _reduced = false;
  bool _statusSyncScheduled = false;

  _AetherStyledFormField<T> get _styledWidget =>
      widget as _AetherStyledFormField<T>;

  String? get _effectiveError => errorText ?? _styledWidget.errorText;
  bool get _hasEffectiveError => _effectiveError?.isNotEmpty == true;

  int _computeStatusKind() {
    final w = _styledWidget;
    final hasError = _hasEffectiveError;
    final hasWarning = !hasError && w.warning?.isNotEmpty == true;
    final hasSuccess =
        !hasError && !hasWarning && w.success?.isNotEmpty == true;
    return hasError
        ? 3
        : hasWarning
        ? 2
        : hasSuccess
        ? 1
        : 0;
  }

  void _observeStatusInBuild(int kind) {
    if (!_statusInit) {
      _statusInit = true;
      _lastStatusKind = kind;
      return;
    }
    if (kind != _lastStatusKind) {
      _scheduleStatusSync();
    }
  }

  void _scheduleStatusSync() {
    if (_statusSyncScheduled) return;
    _statusSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _statusSyncScheduled = false;
      if (!mounted) return;
      _shake.reduceMotion = _reduced;
      _statusSpring.reduceMotion = _reduced;
      _applyStatusTransition(_computeStatusKind());
    });
  }

  void _applyStatusTransition(int kind, {bool forceShakeOnError = false}) {
    final w = _styledWidget;
    _shake.reduceMotion = _reduced;
    _statusSpring.reduceMotion = _reduced;
    if (!_statusInit) {
      _statusInit = true;
      _lastStatusKind = kind;
      return;
    }
    if (kind == _lastStatusKind) {
      if (forceShakeOnError && kind == 3 && w.shakeOnError) {
        shake();
      }
      return;
    }
    _lastStatusKind = kind;
    if (!_reduced && kind > 0) {
      _statusSpring
        ..snapTo(0.45)
        ..animateTo(1.0);
      if (kind == 3 && w.shakeOnError) {
        shake();
      }
    }
  }

  void _syncStatusNow({bool forceShakeOnError = false}) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _scheduleStatusSync();
      return;
    }
    _applyStatusTransition(
      _computeStatusKind(),
      forceShakeOnError: forceShakeOnError,
    );
  }

  void shake() {
    if (!AetherTheme.motionOf(context).reduceMotion) {
      _shake.trigger();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    _reduced = reduced;
    if (_shake.reduceMotion != reduced) {
      if (!reduced || _shake.value == 0.0) {
        _shake.reduceMotion = reduced;
      } else {
        _scheduleStatusSync();
      }
    }
    if (_statusSpring.reduceMotion != reduced) {
      if (!reduced || !_statusSpring.isAnimating) {
        _statusSpring.reduceMotion = reduced;
      } else {
        _scheduleStatusSync();
      }
    }
  }

  @override
  void didUpdateWidget(_AetherStyledFormField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_statusInit && _computeStatusKind() != _lastStatusKind) {
      _scheduleStatusSync();
    }
  }

  @override
  void didChange(T? value) {
    super.didChange(value);
    _syncStatusNow();
  }

  @override
  void reset() {
    super.reset();
    _syncStatusNow();
  }

  @override
  bool validate() {
    final valid = super.validate();
    _syncStatusNow(forceShakeOnError: !valid);
    return valid;
  }

  @override
  void dispose() {
    _shake.dispose();
    _statusSpring.dispose();
    super.dispose();
  }
}

Widget _wrapStyledFormField<T>({
  required FormFieldState<T> state,
  required Widget child,
  String? label,
  bool requiredIndicator = false,
  bool horizontal = false,
  String? helper,
  String? warning,
  String? success,
}) {
  final s = state as _AetherStyledFormFieldState<T>;
  final effectiveError = s._effectiveError;
  final hasError = s._hasEffectiveError;
  s._observeStatusInBuild(s._computeStatusKind());
  return _buildAetherFormFieldChrome(
    context: state.context,
    child: child,
    statusSpring: s._statusSpring,
    shake: s._shake,
    hasError: hasError,
    effectiveError: effectiveError,
    enabled: state.widget.enabled,
    label: label,
    requiredIndicator: requiredIndicator,
    horizontal: horizontal,
    helper: helper,
    warning: warning,
    success: success,
  );
}

class AetherTextFormField extends _AetherStyledFormField<String> {
  AetherTextFormField({
    super.key,
    this.controller,
    String? initialValue,
    FocusNode? focusNode,
    String? label,
    String? helperText,
    super.errorText,
    String? hintText,
    String? semanticLabel,
    String? prefix,
    String? suffix,
    AetherIconName? leadingIcon,
    AetherIconName? trailingIcon,
    bool clearable = false,
    bool password = false,
    bool showCounter = false,
    int? maxLength,
    super.enabled = true,
    bool readOnly = false,
    bool invalid = false,
    bool pill = false,
    bool clearOnEscape = true,
    bool autofocus = false,
    bool monospace = false,
    TextStyle? style,
    AetherControlSize size = AetherControlSize.standard,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    TextCapitalization textCapitalization = TextCapitalization.none,
    Iterable<String>? autofillHints,
    EdgeInsets scrollPadding = const EdgeInsets.all(20.0),
    List<TextInputFormatter>? inputFormatters,
    Widget? prefixWidget,
    Widget? suffixWidget,
    bool tabularFigures = false,
    int minLines = 1,
    int maxLines = 1,
    AetherBacklightStyle? backlight,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : assert(controller == null || initialValue == null),
       super(
         initialValue: controller != null
             ? controller.text
             : (initialValue ?? ''),
         builder: (state) {
           final s = state as _AetherTextFormFieldState;
           final effectiveError = s._effectiveError;
           final hasError = s._hasEffectiveError;
           s._observeStatusInBuild(s._computeStatusKind());
           return MotionTransform(
             motion: s._shake,
             matrix: (sz) => centeredMatrix(sz, 1, Offset(s._shake.value, 0)),
             child: AetherFormFieldScope(
               hasError: hasError,
               errorText: effectiveError,
               enabled: state.widget.enabled,
               child: AetherTextField(
                 controller: s._effectiveController,
                 focusNode: focusNode,
                 label: label,
                 helperText: helperText,
                 errorText: effectiveError,
                 hintText: hintText,
                 semanticLabel: semanticLabel,
                 prefix: prefix,
                 suffix: suffix,
                 leadingIcon: leadingIcon,
                 trailingIcon: trailingIcon,
                 clearable: clearable,
                 password: password,
                 showCounter: showCounter,
                 maxLength: maxLength,
                 enabled: state.widget.enabled,
                 readOnly: readOnly,
                 invalid: invalid || hasError,
                 pill: pill,
                 clearOnEscape: clearOnEscape,
                 autofocus: autofocus,
                 monospace: monospace,
                 style: style,
                 size: size,
                 onChanged: (v) {
                   if (v != state.value) state.didChange(v);
                   onChanged?.call(v);
                 },
                 onSubmitted: onSubmitted,
                 keyboardType: keyboardType,
                 textInputAction: textInputAction,
                 textCapitalization: textCapitalization,
                 autofillHints: autofillHints,
                 scrollPadding: scrollPadding,
                 inputFormatters: inputFormatters,
                 prefixWidget: prefixWidget,
                 suffixWidget: suffixWidget,
                 tabularFigures: tabularFigures,
                 minLines: minLines,
                 maxLines: maxLines,
                 backlight: backlight,
               ),
             ),
           );
         },
       );

  final TextEditingController? controller;

  @override
  FormFieldState<String> createState() => _AetherTextFormFieldState();
}

class _AetherTextFormFieldState extends _AetherStyledFormFieldState<String> {
  AetherTextFieldController? _ownedController;
  late String _initialText;

  AetherTextFormField get _textWidget => widget as AetherTextFormField;
  TextEditingController get _effectiveController =>
      _textWidget.controller ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    _initialText = _textWidget.controller?.text ?? widget.initialValue ?? '';
    if (_textWidget.controller == null) {
      _ownedController = AetherTextFieldController(text: _initialText);
    }
    _effectiveController.addListener(_handleControllerChanged);
  }

  void _handleControllerChanged() {
    final text = _effectiveController.text;
    if (text != value) {
      didChange(text);
    }
  }

  @override
  void didUpdateWidget(AetherTextFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_textWidget.controller != oldWidget.controller) {
      (oldWidget.controller ?? _ownedController)?.removeListener(
        _handleControllerChanged,
      );
      if (oldWidget.controller != null && _textWidget.controller == null) {
        _ownedController = AetherTextFieldController(
          text: oldWidget.controller!.text,
        )..value = oldWidget.controller!.value;
        _initialText = widget.initialValue ?? oldWidget.controller!.text;
      } else if (oldWidget.controller == null &&
          _textWidget.controller != null) {
        _ownedController?.dispose();
        _ownedController = null;
        _initialText = _textWidget.controller!.text;
      } else if (_textWidget.controller != null) {
        _initialText = _textWidget.controller!.text;
      }
      _effectiveController.addListener(_handleControllerChanged);
      if (_effectiveController.text != value) {
        setValue(_effectiveController.text);
      }
    } else if (_textWidget.controller == null &&
        widget.initialValue != oldWidget.initialValue) {
      _initialText = widget.initialValue ?? '';
    }
  }

  @override
  void didChange(String? value) {
    super.didChange(value);
    final next = value ?? '';
    if (_effectiveController.text != next) {
      _effectiveController.text = next;
    }
  }

  @override
  void reset() {
    super.reset();
    if (_textWidget.controller != null) {
      setValue(_initialText);
    }
    final resetText = _textWidget.controller != null
        ? _initialText
        : (widget.initialValue ?? '');
    if (_effectiveController.text != resetText) {
      _effectiveController.text = resetText;
    }
  }

  @override
  void dispose() {
    _effectiveController.removeListener(_handleControllerChanged);
    _ownedController?.dispose();
    super.dispose();
  }
}

class AetherTextAreaFormField extends _AetherStyledFormField<String> {
  AetherTextAreaFormField({
    super.key,
    this.controller,
    String? initialValue,
    String? label,
    String? helperText,
    super.errorText,
    String? hintText,
    ValueChanged<String>? onChanged,
    super.enabled = true,
    bool readOnly = false,
    bool invalid = false,
    bool autoGrow = false,
    FocusNode? focusNode,
    bool autofocus = false,
    String? tooltip,
    String? semanticLabel,
    bool monospace = false,
    TextStyle? style,
    int minLines = 3,
    int maxLines = 8,
    int? maxLength,
    bool showCounter = true,
    TextInputAction? textInputAction,
    TextCapitalization textCapitalization = TextCapitalization.none,
    Iterable<String>? autofillHints,
    EdgeInsets scrollPadding = const EdgeInsets.all(20.0),
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : assert(minLines > 0 && maxLines >= minLines),
       assert(controller == null || initialValue == null),
       super(
         initialValue: controller != null
             ? controller.text
             : (initialValue ?? ''),
         builder: (state) {
           final s = state as _AetherTextAreaFormFieldState;
           final effectiveError = s._effectiveError;
           final hasError = s._hasEffectiveError;
           s._observeStatusInBuild(s._computeStatusKind());
           return MotionTransform(
             motion: s._shake,
             matrix: (sz) => centeredMatrix(sz, 1, Offset(s._shake.value, 0)),
             child: AetherFormFieldScope(
               hasError: hasError,
               errorText: effectiveError,
               enabled: state.widget.enabled,
               child: AetherTextArea(
                 controller: s._effectiveController,
                 label: label,
                 helperText: helperText,
                 errorText: effectiveError,
                 hintText: hintText,
                 onChanged: (v) {
                   if (v != state.value) state.didChange(v);
                   onChanged?.call(v);
                 },
                 enabled: state.widget.enabled,
                 readOnly: readOnly,
                 invalid: invalid || hasError,
                 autoGrow: autoGrow,
                 focusNode: focusNode,
                 autofocus: autofocus,
                 tooltip: tooltip,
                 semanticLabel: semanticLabel,
                 monospace: monospace,
                 style: style,
                 minLines: minLines,
                 maxLines: maxLines,
                 maxLength: maxLength,
                 showCounter: showCounter,
                 textInputAction: textInputAction,
                 textCapitalization: textCapitalization,
                 autofillHints: autofillHints,
                 scrollPadding: scrollPadding,
               ),
             ),
           );
         },
       );

  final AetherTextFieldController? controller;

  @override
  FormFieldState<String> createState() => _AetherTextAreaFormFieldState();
}

class _AetherTextAreaFormFieldState
    extends _AetherStyledFormFieldState<String> {
  AetherTextFieldController? _ownedController;
  late String _initialText;

  AetherTextAreaFormField get _areaWidget => widget as AetherTextAreaFormField;
  AetherTextFieldController get _effectiveController =>
      _areaWidget.controller ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    _initialText = _areaWidget.controller?.text ?? widget.initialValue ?? '';
    if (_areaWidget.controller == null) {
      _ownedController = AetherTextFieldController(text: _initialText);
    }
    _effectiveController.addListener(_handleControllerChanged);
  }

  void _handleControllerChanged() {
    final text = _effectiveController.text;
    if (text != value) {
      didChange(text);
    }
  }

  @override
  void didUpdateWidget(AetherTextAreaFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_areaWidget.controller != oldWidget.controller) {
      (oldWidget.controller ?? _ownedController)?.removeListener(
        _handleControllerChanged,
      );
      if (oldWidget.controller != null && _areaWidget.controller == null) {
        _ownedController = AetherTextFieldController(
          text: oldWidget.controller!.text,
        )..value = oldWidget.controller!.value;
        _initialText = widget.initialValue ?? oldWidget.controller!.text;
      } else if (oldWidget.controller == null &&
          _areaWidget.controller != null) {
        _ownedController?.dispose();
        _ownedController = null;
        _initialText = _areaWidget.controller!.text;
      } else if (_areaWidget.controller != null) {
        _initialText = _areaWidget.controller!.text;
      }
      _effectiveController.addListener(_handleControllerChanged);
      if (_effectiveController.text != value) {
        setValue(_effectiveController.text);
      }
    } else if (_areaWidget.controller == null &&
        widget.initialValue != oldWidget.initialValue) {
      _initialText = widget.initialValue ?? '';
    }
  }

  @override
  void didChange(String? value) {
    super.didChange(value);
    final next = value ?? '';
    if (_effectiveController.text != next) {
      _effectiveController.text = next;
    }
  }

  @override
  void reset() {
    super.reset();
    if (_areaWidget.controller != null) {
      setValue(_initialText);
    }
    final resetText = _areaWidget.controller != null
        ? _initialText
        : (widget.initialValue ?? '');
    if (_effectiveController.text != resetText) {
      _effectiveController.text = resetText;
    }
  }

  @override
  void dispose() {
    _effectiveController.removeListener(_handleControllerChanged);
    _ownedController?.dispose();
    super.dispose();
  }
}

class AetherComboBoxFormField<T> extends _AetherStyledFormField<T> {
  AetherComboBoxFormField({
    super.key,
    required List<T> items,
    super.initialValue,
    ValueChanged<T?>? onChanged,
    String Function(T)? labelFor,
    String placeholder = 'Select',
    bool searchable = false,
    bool clearable = false,
    bool pill = false,
    bool invalid = false,
    super.enabled = true,
    FocusNode? focusNode,
    bool autofocus = false,
    String? tooltip,
    String? semanticLabel,
    bool morphEnabled = true,
    bool adaptToMobileSheet = false,
    String searchHintText = 'Filter…',
    AetherIconName? leadingIcon,
    AetherControlSize size = AetherControlSize.standard,
    AetherOverlayController? controller,
    double popupMaxHeight = 260,
    String? label,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         builder: (state) => _wrapStyledFormField<T>(
           state: state,
           label: label,
           requiredIndicator: requiredIndicator,
           horizontal: horizontal,
           helper: helperText,
           warning: warning,
           success: success,
           child: AetherComboBox<T>(
             items: items,
             value: state.value,
             onChanged: state.widget.enabled
                 ? (v) {
                     state.didChange(v);
                     onChanged?.call(v);
                   }
                 : null,
             labelFor: labelFor,
             placeholder: placeholder,
             searchable: searchable,
             clearable: clearable,
             pill: pill,
             invalid: invalid,
             enabled: state.widget.enabled,
             focusNode: focusNode,
             autofocus: autofocus,
             tooltip: tooltip,
             semanticLabel: semanticLabel,
             morphEnabled: morphEnabled,
             adaptToMobileSheet: adaptToMobileSheet,
             searchHintText: searchHintText,
             leadingIcon: leadingIcon,
             size: size,
             controller: controller,
             popupMaxHeight: popupMaxHeight,
           ),
         ),
       );
}

class AetherSpinBoxFormField extends _AetherStyledFormField<int> {
  AetherSpinBoxFormField({
    super.key,
    int? initialValue,
    ValueChanged<int>? onChanged,
    int from = 0,
    int to = 100,
    int stepSize = 1,
    String? prefix,
    String? suffix,
    bool wrap = false,
    bool editable = true,
    bool invalid = false,
    bool pill = false,
    super.enabled = true,
    FocusNode? focusNode,
    bool autofocus = false,
    String? tooltip,
    String? semanticLabel,
    String? label,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         initialValue: initialValue ?? from,
         builder: (state) => _wrapStyledFormField<int>(
           state: state,
           label: label,
           requiredIndicator: requiredIndicator,
           horizontal: horizontal,
           helper: helperText,
           warning: warning,
           success: success,
           child: AetherSpinBox(
             value: state.value ?? from,
             onChanged: state.widget.enabled
                 ? (v) {
                     state.didChange(v);
                     onChanged?.call(v);
                   }
                 : null,
             from: from,
             to: to,
             stepSize: stepSize,
             prefix: prefix,
             suffix: suffix,
             wrap: wrap,
             editable: editable,
             invalid: invalid,
             pill: pill,
             enabled: state.widget.enabled,
             focusNode: focusNode,
             autofocus: autofocus,
             tooltip: tooltip,
             semanticLabel: semanticLabel,
           ),
         ),
       );
}

class AetherDoubleSpinBoxFormField extends _AetherStyledFormField<double> {
  AetherDoubleSpinBoxFormField({
    super.key,
    double? initialValue,
    ValueChanged<double>? onChanged,
    double from = 0,
    double to = 100,
    double stepSize = .1,
    String? prefix,
    String? suffix,
    int decimals = 2,
    bool scrubbable = true,
    bool editable = true,
    bool wrap = false,
    bool invalid = false,
    bool pill = false,
    super.enabled = true,
    FocusNode? focusNode,
    bool autofocus = false,
    String? tooltip,
    String? semanticLabel,
    String? label,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         initialValue: initialValue ?? from,
         builder: (state) => _wrapStyledFormField<double>(
           state: state,
           label: label,
           requiredIndicator: requiredIndicator,
           horizontal: horizontal,
           helper: helperText,
           warning: warning,
           success: success,
           child: AetherDoubleSpinBox(
             value: state.value ?? from,
             onChanged: state.widget.enabled
                 ? (v) {
                     state.didChange(v);
                     onChanged?.call(v);
                   }
                 : null,
             from: from,
             to: to,
             stepSize: stepSize,
             prefix: prefix,
             suffix: suffix,
             decimals: decimals,
             scrubbable: scrubbable,
             editable: editable,
             wrap: wrap,
             invalid: invalid,
             pill: pill,
             enabled: state.widget.enabled,
             focusNode: focusNode,
             autofocus: autofocus,
             tooltip: tooltip,
             semanticLabel: semanticLabel,
           ),
         ),
       );
}

class AetherDateTimeFormField extends _AetherStyledFormField<DateTime> {
  AetherDateTimeFormField({
    super.key,
    super.initialValue,
    ValueChanged<DateTime?>? onChanged,
    VoidCallback? onClear,
    bool clearable = false,
    String clearLabel = 'Clear',
    String? placeholder,
    DateTime? initialDate,
    AetherControlSize size = AetherControlSize.standard,
    AetherDateTimeMode mode = AetherDateTimeMode.dateTime,
    bool use24Hour = true,
    bool showSeconds = false,
    int minuteStep = 1,
    int firstDayOfWeek = 1,
    int minYear = 1970,
    int maxYear = 2099,
    bool invalid = false,
    bool pill = false,
    super.enabled = true,
    String? label,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         builder: (state) => _wrapStyledFormField<DateTime>(
           state: state,
           label: label,
           requiredIndicator: requiredIndicator,
           horizontal: horizontal,
           helper: helperText,
           warning: warning,
           success: success,
           child: AetherDateTimePicker(
             value: state.value,
             onChanged: (v) {
               if (!state.widget.enabled) return;
               state.didChange(v);
               onChanged?.call(v);
             },
             onClear: (clearable || onClear != null)
                 ? () {
                     if (!state.widget.enabled) return;
                     state.didChange(null);
                     onChanged?.call(null);
                     onClear?.call();
                   }
                 : null,
             clearable: clearable,
             clearLabel: clearLabel,
             placeholder: placeholder,
             initialDate: initialDate,
             size: size,
             mode: mode,
             use24Hour: use24Hour,
             showSeconds: showSeconds,
             minuteStep: minuteStep,
             firstDayOfWeek: firstDayOfWeek,
             minYear: minYear,
             maxYear: maxYear,
             invalid: invalid,
             pill: pill,
             enabled: state.widget.enabled,
           ),
         ),
       );
}

class AetherColorWellFormField extends _AetherStyledFormField<Color> {
  AetherColorWellFormField({
    super.key,
    super.initialValue,
    ValueChanged<Color>? onChanged,
    ValueChanged<Color>? onCommit,
    ValueChanged<Color>? onClosed,
    bool alphaEnabled = true,
    Color? referenceBackground,
    bool showHex = true,
    AetherControlSize size = AetherControlSize.standard,
    List<Color>? swatches,
    VoidCallback? onClear,
    String clearLabel = 'Reset',
    bool isDefault = false,
    bool invalid = false,
    super.enabled = true,
    String? label,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         builder: (state) {
           final well = AetherColorWell(
             value: state.value ?? AetherTheme.colorsOf(state.context).primary,
             onChanged: (v) {
               if (!state.widget.enabled) return;
               state.didChange(v);
               onChanged?.call(v);
             },
             onCommit: onCommit,
             onClosed: onClosed,
             alphaEnabled: alphaEnabled,
             referenceBackground: referenceBackground,
             showHex: showHex,
             size: size,
             swatches: swatches,
             onClear: onClear,
             clearLabel: clearLabel,
             isDefault: isDefault,
             invalid: invalid,
           );
           return _wrapStyledFormField<Color>(
             state: state,
             label: label,
             requiredIndicator: requiredIndicator,
             horizontal: horizontal,
             helper: helperText,
             warning: warning,
             success: success,
             child: IgnorePointer(ignoring: !state.widget.enabled, child: well),
           );
         },
       );
}

class AetherCheckBoxFormField extends _AetherStyledFormField<bool> {
  AetherCheckBoxFormField({
    super.key,
    bool? initialValue,
    ValueChanged<bool?>? onChanged,
    bool tristate = false,
    String? label,
    String? description,
    AetherControlSize size = AetherControlSize.standard,
    AetherTone tone = AetherTone.primary,
    bool invalid = false,
    super.enabled = true,
    FocusNode? focusNode,
    bool autofocus = false,
    String? tooltip,
    String? semanticLabel,
    String? fieldLabel,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         initialValue: initialValue ?? (tristate ? null : false),
         builder: (state) => _wrapStyledFormField<bool>(
           state: state,
           label: fieldLabel,
           requiredIndicator: requiredIndicator,
           horizontal: horizontal,
           helper: helperText,
           warning: warning,
           success: success,
           child: AetherCheckBox(
             value: state.value,
             onChanged: state.widget.enabled
                 ? (v) {
                     state.didChange(v);
                     onChanged?.call(v);
                   }
                 : null,
             tristate: tristate,
             label: label,
             description: description,
             size: size,
             tone: tone,
             invalid: invalid,
             enabled: state.widget.enabled,
             focusNode: focusNode,
             autofocus: autofocus,
             tooltip: tooltip,
             semanticLabel: semanticLabel,
           ),
         ),
       );
}

class AetherRadioFormField<T> extends _AetherStyledFormField<T> {
  AetherRadioFormField({
    super.key,
    List<T>? items,
    Widget? child,
    super.initialValue,
    ValueChanged<T?>? onChanged,
    String Function(T)? labelFor,
    String Function(T)? descriptionFor,
    Axis direction = Axis.vertical,
    double spacing = 8,
    AetherControlSize size = AetherControlSize.standard,
    AetherTone tone = AetherTone.primary,
    bool invalid = false,
    super.enabled = true,
    String? label,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : assert(items != null || child != null),
       super(
         builder: (state) {
           final content =
               child ??
               Flex(
                 direction: direction,
                 mainAxisSize: MainAxisSize.min,
                 crossAxisAlignment: CrossAxisAlignment.start,
                 spacing: spacing,
                 children: [
                   for (final item in items!)
                     AetherRadioButton<T>(
                       value: item,
                       label: labelFor?.call(item) ?? item.toString(),
                       description: descriptionFor?.call(item),
                       size: size,
                       tone: tone,
                       invalid: invalid,
                       enabled: state.widget.enabled,
                     ),
                 ],
               );
           return _wrapStyledFormField<T>(
             state: state,
             label: label,
             requiredIndicator: requiredIndicator,
             horizontal: horizontal,
             helper: helperText,
             warning: warning,
             success: success,
             child: RadioGroup<T>(
               groupValue: state.value,
               onChanged: (v) {
                 if (!state.widget.enabled) return;
                 state.didChange(v);
                 onChanged?.call(v);
               },
               child: content,
             ),
           );
         },
       );
}

class AetherSwitchFormField extends _AetherStyledFormField<bool> {
  AetherSwitchFormField({
    super.key,
    bool super.initialValue = false,
    ValueChanged<bool>? onChanged,
    String? label,
    String? description,
    bool loading = false,
    AetherIconName? checkedIcon,
    AetherIconName? uncheckedIcon,
    AetherTone tone = AetherTone.primary,
    AetherControlSize size = AetherControlSize.standard,
    bool invalid = false,
    super.enabled = true,
    FocusNode? focusNode,
    bool autofocus = false,
    String? tooltip,
    String? semanticLabel,
    String? fieldLabel,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         builder: (state) => _wrapStyledFormField<bool>(
           state: state,
           label: fieldLabel,
           requiredIndicator: requiredIndicator,
           horizontal: horizontal,
           helper: helperText,
           warning: warning,
           success: success,
           child: AetherSwitch(
             value: state.value ?? false,
             onChanged: state.widget.enabled
                 ? (v) {
                     state.didChange(v);
                     onChanged?.call(v);
                   }
                 : null,
             label: label,
             description: description,
             loading: loading,
             checkedIcon: checkedIcon,
             uncheckedIcon: uncheckedIcon,
             tone: tone,
             size: size,
             invalid: invalid,
             enabled: state.widget.enabled,
             focusNode: focusNode,
             autofocus: autofocus,
             tooltip: tooltip,
             semanticLabel: semanticLabel,
           ),
         ),
       );
}

class AetherSliderFormField extends _AetherStyledFormField<double> {
  AetherSliderFormField({
    super.key,
    double? initialValue,
    ValueChanged<double>? onChanged,
    ValueChanged<double>? onChangeStart,
    ValueChanged<double>? onChangeEnd,
    double min = 0,
    double max = 1,
    int? divisions,
    int? snapIntervals,
    double snapStrength = .68,
    bool bipolar = false,
    double? defaultValue,
    bool showTicks = false,
    bool showValueBubble = true,
    bool alwaysShowBubble = false,
    String prefix = '',
    String suffix = '',
    int decimals = 0,
    AetherControlSize size = AetherControlSize.standard,
    AetherTone tone = AetherTone.primary,
    bool invalid = false,
    FocusNode? focusNode,
    String? semanticLabel,
    bool showValueLabel = false,
    double? valueLabelWidth,
    bool tapValueToReset = true,
    super.enabled = true,
    String? label,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         initialValue: initialValue ?? min,
         builder: (state) => _wrapStyledFormField<double>(
           state: state,
           label: label,
           requiredIndicator: requiredIndicator,
           horizontal: horizontal,
           helper: helperText,
           warning: warning,
           success: success,
           child: AetherSlider(
             value: state.value ?? min,
             onChanged: state.widget.enabled
                 ? (v) {
                     state.didChange(v);
                     onChanged?.call(v);
                   }
                 : null,
             onChangeStart: onChangeStart,
             onChangeEnd: onChangeEnd,
             min: min,
             max: max,
             divisions: divisions,
             snapIntervals: snapIntervals,
             snapStrength: snapStrength,
             bipolar: bipolar,
             defaultValue: defaultValue,
             showTicks: showTicks,
             showValueBubble: showValueBubble,
             alwaysShowBubble: alwaysShowBubble,
             prefix: prefix,
             suffix: suffix,
             decimals: decimals,
             size: size,
             tone: tone,
             invalid: invalid,
             focusNode: focusNode,
             semanticLabel: semanticLabel,
             showValueLabel: showValueLabel,
             valueLabelWidth: valueLabelWidth,
             tapValueToReset: tapValueToReset,
           ),
         ),
       );
}

class AetherRangeSliderFormField extends _AetherStyledFormField<RangeValues> {
  AetherRangeSliderFormField({
    super.key,
    RangeValues? initialValue,
    ValueChanged<RangeValues>? onChanged,
    double min = 0,
    double max = 1,
    double minSpan = 0,
    int? divisions,
    bool showTicks = false,
    bool showValueBubble = true,
    bool alwaysShowBubble = false,
    String prefix = '',
    String suffix = '',
    int decimals = 0,
    AetherTone tone = AetherTone.primary,
    AetherControlSize size = AetherControlSize.standard,
    bool invalid = false,
    FocusNode? focusNode,
    String? semanticLabel,
    super.enabled = true,
    String? label,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         initialValue: initialValue ?? RangeValues(min, max),
         builder: (state) => _wrapStyledFormField<RangeValues>(
           state: state,
           label: label,
           requiredIndicator: requiredIndicator,
           horizontal: horizontal,
           helper: helperText,
           warning: warning,
           success: success,
           child: AetherRangeSlider(
             values: state.value ?? RangeValues(min, max),
             onChanged: state.widget.enabled
                 ? (v) {
                     state.didChange(v);
                     onChanged?.call(v);
                   }
                 : null,
             min: min,
             max: max,
             minSpan: minSpan,
             divisions: divisions,
             showTicks: showTicks,
             showValueBubble: showValueBubble,
             alwaysShowBubble: alwaysShowBubble,
             prefix: prefix,
             suffix: suffix,
             decimals: decimals,
             tone: tone,
             size: size,
             invalid: invalid,
             focusNode: focusNode,
             semanticLabel: semanticLabel,
           ),
         ),
       );
}

class AetherKeySequenceFormField extends _AetherStyledFormField<List<String>> {
  AetherKeySequenceFormField({
    super.key,
    List<String> initialValue = const [],
    int maxChordLength = 1,
    ValueChanged<List<String>>? onChanged,
    String? Function(List<String>)? conflictChecker,
    bool invalid = false,
    bool clearable = true,
    super.enabled = true,
    String? label,
    String? helperText,
    super.warning,
    super.success,
    super.errorText,
    bool requiredIndicator = false,
    bool horizontal = false,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.restorationId,
    super.shakeOnError = true,
  }) : super(
         initialValue: List<String>.unmodifiable(initialValue),
         builder: (state) {
           final s = state as _AetherKeySequenceFormFieldState;
           return _wrapStyledFormField<List<String>>(
             state: state,
             label: label,
             requiredIndicator: requiredIndicator,
             horizontal: horizontal,
             helper: helperText,
             warning: warning,
             success: success,
             child: AetherKeySequenceInput(
               key: s._inputKey,
               initialValue: state.value ?? const [],
               maxChordLength: maxChordLength,
               onChanged: (v) {
                 if (s._syncingFromField) return;
                 state.didChange(List<String>.unmodifiable(v));
                 onChanged?.call(v);
               },
               conflictChecker: conflictChecker,
               invalid: invalid,
               clearable: clearable,
               enabled: state.widget.enabled,
             ),
           );
         },
       );

  @override
  FormFieldState<List<String>> createState() =>
      _AetherKeySequenceFormFieldState();
}

class _AetherKeySequenceFormFieldState
    extends _AetherStyledFormFieldState<List<String>> {
  final _inputKey = GlobalKey<AetherKeySequenceInputState>();
  bool _syncingFromField = false;

  void _syncInput(List<String> chords) {
    final input = _inputKey.currentState;
    if (input == null) return;
    _syncingFromField = true;
    try {
      input.setSequence(chords);
    } finally {
      _syncingFromField = false;
    }
  }

  @override
  void didChange(List<String>? value) {
    final next = List<String>.unmodifiable(value ?? const []);
    super.didChange(next);
    if (!_syncingFromField) {
      _syncInput(next);
    }
  }

  @override
  void reset() {
    super.reset();
    _syncInput(widget.initialValue ?? const []);
  }
}
