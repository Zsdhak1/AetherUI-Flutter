part of 'controls.dart';

class AetherTextArea extends StatefulWidget {
  const AetherTextArea({
    super.key,
    this.controller,
    this.initialValue,
    this.label,
    this.helperText,
    this.errorText,
    this.hintText,
    this.onChanged,
    this.enabled = true,
    this.readOnly = false,
    this.invalid = false,
    this.autoGrow = false,
    this.focusNode,
    this.autofocus = false,
    this.tooltip,
    this.semanticLabel,
    this.monospace = false,
    this.style,
    this.minLines = 3,
    this.maxLines = 8,
    this.maxLength,
    this.showCounter = true,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.scrollPadding = const EdgeInsets.all(20.0),
  }) : assert(minLines > 0 && maxLines >= minLines),
       assert(controller == null || initialValue == null);
  final AetherTextFieldController? controller;
  final FocusNode? focusNode;
  final String? initialValue,
      label,
      helperText,
      errorText,
      hintText,
      tooltip,
      semanticLabel;
  final ValueChanged<String>? onChanged;
  final bool enabled,
      readOnly,
      invalid,
      autoGrow,
      autofocus,
      monospace,
      showCounter;
  final TextStyle? style;
  final int minLines, maxLines;
  final int? maxLength;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final EdgeInsets scrollPadding;
  @override
  AetherTextAreaState createState() => AetherTextAreaState();
}

class AetherTextAreaState extends State<AetherTextArea> {
  late final local = AetherTextFieldController(text: widget.initialValue);
  void shake() => (widget.controller ?? local).shake();
  @override
  void dispose() {
    local.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isInvalid =
        widget.invalid ||
        (AetherFormFieldScope.maybeOf(context)?.hasError ?? false);
    return wrapAetherControlTooltip(
      tooltip: widget.tooltip,
      child: AetherTextField(
        controller: widget.controller ?? local,
        focusNode: widget.focusNode,
        label: widget.label,
        helperText: widget.helperText,
        errorText: widget.errorText,
        hintText: widget.hintText,
        semanticLabel: widget.semanticLabel,
        enabled: widget.enabled,
        readOnly: widget.readOnly,
        invalid: isInvalid,
        autofocus: widget.autofocus,
        monospace: widget.monospace,
        style: widget.style,
        minLines: widget.minLines,
        maxLines: widget.autoGrow ? widget.maxLines : widget.minLines,
        keyboardType: TextInputType.multiline,
        textInputAction: widget.textInputAction,
        textCapitalization: widget.textCapitalization,
        autofillHints: widget.autofillHints,
        scrollPadding: widget.scrollPadding,
        onChanged: widget.onChanged,
        maxLength: widget.maxLength,
        showCounter: widget.showCounter,
      ),
    );
  }
}

class AetherFormFieldScope extends InheritedWidget {
  const AetherFormFieldScope({
    super.key,
    required this.hasError,
    required this.errorText,
    required this.enabled,
    required super.child,
  });

  final bool hasError;
  final String? errorText;
  final bool enabled;

  static AetherFormFieldScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AetherFormFieldScope>();

  @override
  bool updateShouldNotify(AetherFormFieldScope oldWidget) =>
      hasError != oldWidget.hasError ||
      errorText != oldWidget.errorText ||
      enabled != oldWidget.enabled;
}

Widget _buildAetherFormFieldChrome({
  required BuildContext context,
  required Widget child,
  required AetherSpringController statusSpring,
  required AetherShakeController shake,
  required bool hasError,
  required String? effectiveError,
  required bool enabled,
  String? label,
  bool requiredIndicator = false,
  bool horizontal = false,
  String? helper,
  String? warning,
  String? success,
}) {
  final c = AetherTheme.colorsOf(context);
  final reduced = AetherTheme.motionOf(context).reduceMotion;
  final hasWarning = !hasError && warning?.isNotEmpty == true;
  final hasSuccess = !hasError && !hasWarning && success?.isNotEmpty == true;
  final labelColor = hasError
      ? c.danger
      : hasWarning
      ? c.semantic.warning.base
      : c.onSurface;
  final caption = label == null
      ? null
      : Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: AetherAnimatedColor(
                color: labelColor,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOutCubic,
                reduceMotion: reduced,
                builder: (_, color, _) =>
                    AetherText(label, emphasized: true, color: color),
              ),
            ),
            if (requiredIndicator) AetherText(' *', color: c.danger),
          ],
        );
  final status = hasError
      ? effectiveError
      : hasWarning
      ? warning
      : hasSuccess
      ? success
      : helper;
  final statusIcon = hasError
      ? AetherIcons.error
      : hasWarning
      ? AetherIcons.warning
      : hasSuccess
      ? AetherIcons.checkCircle
      : null;
  final statusColor = hasError
      ? c.danger
      : hasWarning
      ? c.semantic.warning.base
      : hasSuccess
      ? c.semantic.success.base
      : c.onSurfaceVariant;
  final scopedChild = AetherFormFieldScope(
    hasError: hasError,
    errorText: effectiveError,
    enabled: enabled,
    child: child,
  );
  final field = Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 7,
    children: [
      scopedChild,
      if (status != null)
        Semantics(
          liveRegion: true,
          child: ListenableBuilder(
            listenable: statusSpring,
            builder: (_, _) {
              final v = reduced ? 1.0 : statusSpring.value;
              final clamped = v.clamp(0.0, 1.0);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  if (statusIcon != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 1.5),
                      child: Transform.scale(
                        scale: math.max(0.0, v),
                        child: AetherIcon(
                          statusIcon,
                          size: 14,
                          color: statusColor,
                        ),
                      ),
                    ),
                  Flexible(
                    child: Opacity(
                      opacity: clamped,
                      child: Transform.translate(
                        offset: Offset(0, (1.0 - clamped) * 4.0),
                        child: AetherText(
                          status,
                          role: AetherTypeRole.bodySmall,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
    ],
  );
  final content = caption == null
      ? field
      : horizontal
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Flexible(child: caption),
            Expanded(flex: 3, child: field),
          ],
        )
      : Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [caption, field],
        );
  return MotionTransform(
    motion: shake,
    matrix: (size) => centeredMatrix(size, 1, Offset(shake.value, 0)),
    child: content,
  );
}

class AetherFormField<T> extends FormField<T> {
  AetherFormField({
    super.key,
    required String label,
    required FormFieldBuilder<T> builder,
    super.validator,
    super.initialValue,
    super.onSaved,
    super.enabled,
    super.autovalidateMode,
    bool requiredIndicator = false,
    bool horizontal = false,
    this.helper,
    this.warning,
    this.success,
    this.errorText,
    this.shakeOnError = true,
  }) : super(
         builder: (state) {
           final formState = state as AetherFormFieldState<T>;
           final effectiveError = state.errorText ?? errorText;
           final hasError = effectiveError?.isNotEmpty == true;
           final statusKind = formState._computeStatusKind();
           formState._observeStatusInBuild(statusKind);
           return _buildAetherFormFieldChrome(
             context: state.context,
             child: builder(state),
             statusSpring: formState._statusSpring,
             shake: formState._shake,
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
         },
       );
  final String? helper, warning, success, errorText;
  final bool shakeOnError;
  @override
  AetherFormFieldState<T> createState() => AetherFormFieldState<T>();
}

class AetherFormFieldState<T> extends FormFieldState<T> {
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

  int _computeStatusKind() {
    final formWidget = widget as AetherFormField<T>;
    final effectiveError = errorText ?? formWidget.errorText;
    final hasError = effectiveError?.isNotEmpty == true;
    final hasWarning = !hasError && formWidget.warning?.isNotEmpty == true;
    final hasSuccess =
        !hasError && !hasWarning && formWidget.success?.isNotEmpty == true;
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
    final formWidget = widget as AetherFormField<T>;
    _shake.reduceMotion = _reduced;
    _statusSpring.reduceMotion = _reduced;
    if (!_statusInit) {
      _statusInit = true;
      _lastStatusKind = kind;
      return;
    }
    if (kind == _lastStatusKind) {
      if (forceShakeOnError && kind == 3 && formWidget.shakeOnError) {
        shake();
      }
      return;
    }
    _lastStatusKind = kind;
    if (!_reduced && kind > 0) {
      _statusSpring
        ..snapTo(0.45)
        ..animateTo(1.0);
      if (kind == 3 && formWidget.shakeOnError) {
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
  void didUpdateWidget(AetherFormField<T> oldWidget) {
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

  /// Triggers the 250 ms 5-segment left-first rejection shake.
  void shake() {
    if (!AetherTheme.motionOf(context).reduceMotion) {
      _shake.trigger();
    }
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

class AetherKbd extends StatelessWidget {
  const AetherKbd(
    this.chord, {
    super.key,
    this.small = false,
    this.active = false,
  });
  final String chord;
  final bool small, active;
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final mono = AetherTheme.typographyOf(context).monoBody;
    final lab = AetherSurfaceLab.maybeOf(context);
    final dark = c.scheme.brightness == Brightness.dark;
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    final line = AetherTheme.hairlineOf(context);
    final capH = small ? 18.0 : 22.0;
    final capMinW = small ? 18.0 : 22.0;
    final padH = small ? 5.0 : 6.0;
    final radius = BorderRadius.circular(4);
    final inactiveBevelColor = dark ? c.shadow : c.outline;
    final inactiveLipColor = c.shadow.withValues(alpha: dark ? 0.25 : 0.11);
    final faceColor = active ? c.primaryContainer : c.surfaceContainerHighest;
    final borderColor = active ? c.primary : c.outlineVariant;
    final textColor = active ? c.onPrimaryContainer : c.onSurface;
    return Wrap(
      spacing: small ? 2 : 3,
      runSpacing: 4,
      children: [
        for (final key in chord == '+' ? ['+'] : chord.split('+'))
          AetherAnimatedColor(
            color: faceColor,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOutCubic,
            reduceMotion: reduced,
            builder: (_, bg, _) => AetherAnimatedColor(
              color: borderColor,
              duration: const Duration(milliseconds: 110),
              curve: Curves.easeOutCubic,
              reduceMotion: reduced,
              builder: (_, border, _) => ConstrainedBox(
                constraints: BoxConstraints(minWidth: capMinW, minHeight: capH),
                child: SizedBox(
                  height: capH,
                  child: Stack(
                    alignment: Alignment.topLeft,
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: math.max(4.0, capH - 1),
                        child: Opacity(
                          opacity: active
                              ? (dark ? 0.47 : 0.36)
                              : (dark ? 0.72 : 0.35),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: active ? c.primary : inactiveBevelColor,
                              borderRadius: radius,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(
                          top: active ? 1.0 : 0.0,
                          bottom: active ? 0.0 : 1.0,
                        ),
                        child: SizedBox(
                          height: math.max(4.0, capH - 1),
                          child: AetherSurfaceBox(
                            lab: lab,
                            borderRadius: radius,
                            fill: bg,
                            borderColor: border,
                            borderWidth: line,
                            height: .55,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                if (dark && !active)
                                  Positioned(
                                    left: 2,
                                    right: 2,
                                    top: line,
                                    height: line,
                                    child: ColoredBox(
                                      color: c.onSurface.withValues(
                                        alpha: 0.125,
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  left: 2,
                                  right: 2,
                                  bottom: line,
                                  height: line,
                                  child: Opacity(
                                    opacity: active ? 0.30 : 1.0,
                                    child: ColoredBox(
                                      color: active
                                          ? c.primary
                                          : inactiveLipColor,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: padH,
                                  ),
                                  child: Center(
                                    widthFactor: 1,
                                    child: Text(
                                      key.trim(),
                                      style: TextStyle(
                                        fontFamily: mono.fontFamily,
                                        fontFamilyFallback:
                                            mono.fontFamilyFallback,
                                        fontSize: small ? 10 : 12,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
