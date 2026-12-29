import 'package:material_ui/material_ui.dart';

import '../motion/spring_spec.dart';

/// Type definition for spring pair.
typedef AetherSpringPair = ({AetherSpringSpec enter, AetherSpringSpec exit});

AetherSpringSpec _spec(double k, double z) =>
    AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: k,
      dampingRatio: z,
    );
AetherSpringPair _pair(
  double k,
  double z, [
  double? releaseK,
  double? releaseZ,
]) => (enter: _spec(k, z), exit: _spec(releaseK ?? k, releaseZ ?? z));

/// Theme extension carrying motion tokens.
final class AetherMotionTokens extends ThemeExtension<AetherMotionTokens> {
  /// Creates an [AetherMotionTokens].
  const AetherMotionTokens({
    this.reduceMotion = false,
    this.pauseAnimationsWhenHidden = true,
  });

  /// Whether reduce motion is enabled.
  final bool reduceMotion, pauseAnimationsWhenHidden;

  /// The micro snappy configuration.
  static final microSnappy = AetherSpringSpec.microSnappy;

  /// The popover snappy configuration.
  static final popoverSnappy = AetherSpringSpec.popoverSnappy;

  /// The sheet smooth configuration.
  static final sheetSmooth = AetherSpringSpec.sheetSmooth;

  /// The dialog enter configuration.
  static final dialogEnter = AetherSpringSpec.dialogEnter;

  /// Freeze the last valid geometry on exit and fade only the opacity.
  static final hoverGeometry = _spec(680, .72);

  /// The button press configuration.
  static final buttonPress = _pair(11000, 1, 950, .62);

  /// The button hover configuration.
  static final buttonHover = _pair(1100, .72, 950, .62);

  /// The button radius configuration.
  static final buttonRadius = _pair(11000, 1, 950, .66);

  /// The icon button press configuration.
  static final iconButtonPress = _pair(11000, 1, 950, .60);

  /// The magnetic configuration.
  static final magnetic = _pair(420, .78, 520, .64);

  /// The icon magnetic configuration.
  static final iconMagnetic = _pair(440, .76, 540, .62);

  /// The icon radius configuration.
  static final iconRadius = _pair(11000, 1, 950, .64);

  /// The card magnetic configuration.
  static final cardMagnetic = _pair(280, .80);

  /// The card hover configuration.
  static final cardHover = _pair(650, .72, 780, .64);

  /// The badge appear configuration.
  static final badgeAppear = _pair(950, .56, 1800, 1);

  /// The badge bump configuration.
  static final badgeBump = _pair(850, .54);

  /// The tag press configuration.
  static final tagPress = _pair(1600, .85, 900, .62);

  /// The tag check configuration.
  static final tagCheck = _pair(900, .68);

  /// The card press configuration.
  static final cardPress = _pair(9500, 1, 780, .64);

  /// The input focus configuration.
  static final inputFocus = _pair(520, .42, 560, .52);

  /// The hover opacity configuration.
  static final hoverOpacity = _pair(1400, .90);

  /// The grab lift configuration.
  static final grabLift = _pair(1600, .66, 950, .64);

  /// The segmented follow configuration.
  static final segmentedFollow = _pair(1800, .92, 780, .70);

  /// The tab follow configuration.
  static final tabFollow = _pair(1800, .92, 780, .70);

  /// The rail follow configuration.
  static final railFollow = _pair(1800, .92, 720, .74);

  /// The navigation bar follow configuration.
  static final navigationBarFollow = _pair(1800, .92, 680, .74);

  /// The switch thumb configuration.
  static final switchThumb = _pair(1800, .90, 780, .66);

  /// The slider continuous configuration.
  static final sliderContinuous = _pair(2400, .94, 820, .72);

  /// The slider discrete configuration.
  static final sliderDiscrete = _pair(1100, .72, 820, .72);

  /// The slider bloom configuration.
  static final sliderBloom = _pair(1500, .62, 900, .60);

  /// The slider bubble configuration.
  static final sliderBubble = _pair(920, .64, 1200, .85);

  /// The checkbox box configuration.
  static final checkboxBox = _pair(1800, .72, 900, .56);

  /// The checkbox check configuration.
  static final checkboxCheck = _pair(950, .56, 1400, .85);

  /// The radio dot configuration.
  static final radioDot = _pair(950, .54, 1400, .86);

  /// The expressive morph configuration.
  static final expressiveMorph = _pair(420, .62);

  /// The expressive amplitude configuration.
  static final expressiveAmplitude = _pair(680, .68);

  /// The expressive icon pop configuration.
  static final expressiveIconPop = _pair(780, .56);

  /// The expander height configuration.
  static final expanderHeight = _pair(460, .78);

  /// The toast configuration.
  static final toast = _pair(520, .72, 920, .98);

  /// The toast reorder configuration.
  static final toastReorder = _pair(520, .78);

  /// The split chevron configuration.
  static final splitChevron = _pair(620, .68);

  /// The fab expand configuration.
  static final fabExpand = _pair(620, .78);

  /// The fab menu configuration.
  static final fabMenu = _pair(580, .72, 880, .90);

  /// The value kick configuration.
  static final valueKick = _spec(680, .46);

  /// The progress configuration.
  static final progress = _pair(420, .94);

  /// The title bar press configuration.
  static final titleBarPress = _pair(9000, 1, 950, .62);
  @override
  AetherMotionTokens copyWith({
    bool? reduceMotion,
    bool? pauseAnimationsWhenHidden,
  }) => AetherMotionTokens(
    reduceMotion: reduceMotion ?? this.reduceMotion,
    pauseAnimationsWhenHidden:
        pauseAnimationsWhenHidden ?? this.pauseAnimationsWhenHidden,
  );
  @override
  AetherMotionTokens lerp(AetherMotionTokens? other, double t) =>
      t < .5 ? this : other ?? this;
}
