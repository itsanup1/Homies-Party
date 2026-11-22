import 'dart:math' as math;

/// Centralized configuration and physics tuning parameters for Ten-Pin Bowling.
class BowlingConfig {
  const BowlingConfig._();

  // --- Lane Geometry (Centimeters in Virtual 3D Space) ---
  /// Width of the regulation wooden lane surface.
  static const double laneWidth = 105.0; // cm (~41.5 inches)
  static const double laneHalfWidth = laneWidth / 2.0;

  /// Length from foul line to the headpin (Pin 1).
  static const double laneLength = 1800.0; // cm (~60 feet, scaled for gameplay)

  /// Distance from foul line where the ball starts.
  static const double ballStartZ = 80.0; // cm in front of foul line

  /// Width of each side gutter.
  static const double gutterWidth = 24.0; // cm

  /// Depth of gutter drop.
  static const double gutterDepth = 12.0; // cm

  /// Total pit length behind the pin deck.
  static const double pitLength = 220.0; // cm

  // --- Bowling Ball Dimensions & Physics ---
  /// Regulation bowling ball radius.
  static const double ballRadius = 10.8; // cm (~4.25 inches radius, ~8.5 inch diameter)

  /// Mass of a standard 14-16 lb bowling ball (scaled).
  static const double ballMass = 6.8; // kg

  /// Coefficient of rolling friction along the oiled lane.
  static const double laneFriction = 0.08;

  /// Hook curve drift acceleration multiplier.
  static const double hookDriftMultiplier = 140.0;

  /// Speed limits (cm/s).
  static const double minRollSpeed = 700.0;
  static const double defaultRollSpeed = 1100.0;
  static const double maxRollSpeed = 1600.0;

  // --- Bowling Pin Dimensions & Layout ---
  /// Bowling pin base radius.
  static const double pinBaseRadius = 6.0; // cm

  /// Bowling pin height.
  static const double pinHeight = 38.0; // cm (~15 inches)

  /// Mass of a bowling pin (~3.5 lbs).
  static const double pinMass = 1.6; // kg

  /// Center-to-center pin spacing in the equilateral triangle grid.
  static const double pinSpacing = 30.5; // cm (~12 inches)

  /// Row offset distance: pinSpacing * sqrt(3) / 2.
  static final double pinRowDistance = pinSpacing * math.sqrt(3.0) / 2.0;

  /// Pin tumble threshold: angle in radians past which a pin is considered knocked.
  static const double pinKnockAngleThreshold = 0.52; // ~30 degrees

  /// Pin displacement threshold: displacement from origin past which pin is knocked.
  static const double pinDisplacementThreshold = 13.0; // cm

  // --- Collision & Bounce Parameters ---
  /// Ball-to-pin restitution (bounciness).
  static const double ballPinRestitution = 0.72;

  /// Pin-to-pin restitution.
  static const double pinPinRestitution = 0.85;

  /// Pin kinetic sliding friction on the lane.
  static const double pinFriction = 0.45;

  /// Gravity acceleration for tumbling pins ($cm/s^2$).
  static const double gravity = 980.0;

  // --- Game Rules & Frames ---
  /// Standard game frames per player.
  static const int totalFrames = 4;

  /// Maximum pins in a full rack.
  static const int totalPins = 10;

  /// Perfect score with 4 frames (all strikes = 4 x 30).
  static const int perfectGameScore = 120;

  // --- Swipe & Controls Tuning ---
  static const double minSwipeDistance = 25.0; // pixels
  static const double maxSwipeDistance = 280.0; // pixels
  static const double maxAimAngleRadians = 0.28; // ~16 degrees
}
