/// Defines the available overlay layer options.
enum AetherOverlayLayer {
  /// The drawer option.
  drawer(100),

  /// The dialog option.
  dialog(200),

  /// The popover option.
  popover(300),

  /// The menu option.
  menu(400),

  /// The command palette option.
  commandPalette(500),

  /// The toast option.
  toast(600),

  /// The tooltip option.
  tooltip(700);

  const AetherOverlayLayer(this.z);

  /// The z configuration.
  final int z;
}
