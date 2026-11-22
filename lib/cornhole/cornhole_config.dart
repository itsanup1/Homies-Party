import 'dart:math' as math;

/// Central configuration for Cornhole gameplay, board geometry,
/// bag physics, throwing controls, scoring, and AI tuning.
class CornholeConfig {
  CornholeConfig._();

  // --- Court & Board Geometry (World Coordinates in cm) ---
  /// Board width (regulation ~2 ft = ~60 cm).
  static const double boardWidth = 60.0;

  /// Board length (regulation ~4 ft = ~120 cm).
  static const double boardLength = 120.0;

  /// Front edge height off the grass (regulation ~3-4 in = ~8 cm).
  static const double boardFrontHeight = 8.0;

  /// Back edge height off the grass (regulation ~12 in = ~30 cm).
  static const double boardBackHeight = 30.0;

  /// Angle of the inclined board plane in radians.
  /// theta = asin((30 - 8) / 120) ~= 0.184 rad (~10.5 degrees).
  static double get boardInclineAngle =>
      math.asin((boardBackHeight - boardFrontHeight) / boardLength);

  /// Radius of the regulation 6-inch diameter hole (7.5 cm).
  static const double holeRadius = 7.5;

  /// Hole center lateral coordinate X (centered on board).
  static const double holeCenterX = 0.0;

  /// Hole center Y coordinate (9 inches = 23 cm from back edge).
  static const double holeCenterY = boardLength - 23.0; // 97.0 cm

  /// Virtual throw line distance from front edge of the board.
  static const double throwDistance = 60.0; // cm

  /// Height from which player releases the bag.
  static const double releaseHeight = 25.0; // cm

  // --- Bag Specifications ---
  /// Bag radius in world coordinates (~7.5 cm).
  static const double bagRadius = 7.5;

  /// Bag mass in kg (~16 oz = ~0.45 kg).
  static const double bagMass = 0.45;

  // --- Physics & Environmental Constants ---
  /// Gravity acceleration in cm/s^2.
  static const double gravity = 980.0;

  /// Air resistance coefficient.
  static const double airDrag = 0.0006;

  /// Board surface restitution (bounciness). Low for fabric beanbag on wood.
  static const double boardRestitution = 0.18;

  /// Kinetic friction coefficient between fabric bag and smooth lacquered wood.
  static const double boardKineticFriction = 0.38;

  /// Static friction coefficient on wood (bag stays in place once slowed down).
  static const double boardStaticFriction = 0.45;

  /// Ground (grass) restitution. Grass absorbs almost all vertical bounce.
  static const double groundRestitution = 0.04;

  /// Ground (grass) friction. Thick grass stops sliding very quickly.
  static const double groundFriction = 0.90;

  /// Restitution coefficient for bag-to-bag collisions.
  static const double bagCollisionRestitution = 0.45;

  /// Linear velocity below which a bag comes to complete rest.
  static const double velocityRestThreshold = 3.0; // cm/s

  // --- Throw & Gesture Tuning ---
  /// Minimum touch drag distance to register a flick throw.
  static const double minDragDistance = 12.0;

  /// Maximum touch drag distance for max power.
  static const double maxDragDistance = 130.0;

  /// Minimum launch speed in cm/s.
  static const double minLaunchSpeed = 300.0;

  /// Maximum launch speed in cm/s.
  static const double maxLaunchSpeed = 490.0;

  /// Base pitch release angle in radians (~33 degrees).
  static const double basePitchAngle = 0.58;

  /// Natural random angle variance max (radians, ~0.8 degrees).
  static const double randomAngleVarianceMax = 0.014;

  /// Natural random power variance max (~2%).
  static const double randomPowerVarianceMax = 0.020;

  /// Maximum wind drift speed in cm/s.
  static const double maxWindSpeed = 18.0;

  // --- Rules & Scoring ---
  /// Bags per player per round.
  static const int bagsPerPlayerPerRound = 4;

  /// Total bags in one round.
  static const int totalBagsPerRound = bagsPerPlayerPerRound * 2;

  /// Standard winning score (first to reach or exceed).
  static const int targetWinScore = 21;

  /// Maximum number of rounds before match ends by highest score.
  static const int maxRounds = 8;

  /// Points awarded for a bag in the hole.
  static const int pointsInHole = 3;

  /// Points awarded for a bag resting on the board.
  static const int pointsOnBoard = 1;

  /// Points awarded for a bag on the ground / off the board.
  static const int pointsOffBoard = 0;
}
