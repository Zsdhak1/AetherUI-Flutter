/// Defines the available input modality options.
enum AetherInputModality {
  /// The mouse option.
  mouse,

  /// The pen option.
  pen,

  /// The touch option.
  touch;

  /// Whether hover suppressed is active.
  bool get hoverSuppressed => this == touch;

  /// The drag threshold value.
  double get dragThreshold => hoverSuppressed ? 12 : 6;
}

/// Defines the available haptic style options.
enum AetherHapticStyle {
  /// The light option.
  light,

  /// The selection option.
  selection,

  /// The impact option.
  impact,

  /// The success option.
  success,

  /// The warning option.
  warning,

  /// The error option.
  error,
}
