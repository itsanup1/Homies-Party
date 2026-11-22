/// Centralized physics configuration and tuning constants for the Bounce platformer.
/// Pure Dart with zero Flutter framework dependencies.
class BounceConfig {
  BounceConfig._();

  /// Default radius of the player ball in world pixels.
  static const double defaultBallRadius = 18.0;

  /// Downward gravitational acceleration in px/s^2.
  static const double gravity = 1100.0;

  /// Horizontal roll acceleration applied when holding left/right in px/s^2.
  static const double rollAcceleration = 650.0;

  /// Maximum linear horizontal rolling speed in px/s.
  static const double maxHorizontalSpeed = 260.0;

  /// Horizontal rolling friction deceleration factor per second when on ground with no input.
  static const double groundFriction = 8.0;

  /// Mild aerodynamic drag deceleration factor per second when airborne with no input.
  static const double airDrag = 1.2;

  /// Initial upward vertical velocity impulse imparted on jump in px/s (negative is upward).
  static const double jumpImpulse = -480.0;

  /// Default coefficient of restitution (bounciness) for normal ground and stone platforms.
  static const double defaultRestitution = 0.35;

  /// High coefficient of restitution for springboards and trampolines.
  static const double springboardRestitution = 1.35;

  /// Minimum impact velocity required to trigger a bounce.
  /// Below this threshold, vertical velocity zeroes out to prevent micro-jitter.
  static const double minBounceVelocity = 45.0;

  /// Maximum downward terminal falling speed in px/s.
  static const double terminalVelocity = 850.0;

  /// Target sub-stepping frequency in Hertz for continuous collision resolution.
  static const int subStepFrequency = 120;

  /// Fixed sub-step delta time in seconds (1 / 120 s ≈ 0.008333 s).
  static const double fixedSubStepDt = 1.0 / subStepFrequency;

  /// Maximum allowed frame delta time to clamp large pauses or background resumes.
  static const double maxFrameDelta = 0.1;

  /// Dynamic squash & stretch relaxation rate towards neutral (1.0, 1.0) per second.
  static const double squashRelaxationRate = 9.0;

  /// Window duration in seconds where the ball can still jump after rolling off a ledge.
  static const double coyoteTime = 0.10; // 100 ms

  /// Window duration in seconds to buffer an early jump input before landing.
  static const double jumpBufferTime = 0.12; // 120 ms

  /// Multiplier applied to horizontal roll acceleration while airborne.
  /// Preserves responsive air-steering while requiring intentional momentum commitment.
  static const double airAccelerationMultiplier = 0.72;

  /// Upward velocity damping factor applied when jump button is released early (variable jump height).
  static const double jumpCutMultiplier = 0.50;

  /// Dedicated upward velocity boost imparted by springboards and trampolines in px/s (negative is upward).
  static const double springboardImpulse = -650.0;
}
