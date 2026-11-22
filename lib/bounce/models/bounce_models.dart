import '../bounce_config.dart';
import '../bounce_vec2.dart';

/// Current dynamic movement state of the ball.
enum BallMovementState {
  idle,
  rollingLeft,
  rollingRight,
  jumping,
  falling,
  bouncing,
}

/// Immutable snapshot of the ball's physical state.
/// Pure Dart with zero Flutter framework dependencies.
class BallState {
  final BounceVec2 position;
  final BounceVec2 velocity;
  final double radius;
  final double rotation;
  final double angularVelocity;
  final bool isGrounded;
  final double squashX;
  final double squashY;
  final BallMovementState movementState;
  final double coyoteTimer;
  final double jumpBufferTimer;
  final bool hasJumped;
  final bool jumpCutApplied;

  const BallState({
    required this.position,
    this.velocity = BounceVec2.zero,
    this.radius = BounceConfig.defaultBallRadius,
    this.rotation = 0.0,
    this.angularVelocity = 0.0,
    this.isGrounded = false,
    this.squashX = 1.0,
    this.squashY = 1.0,
    this.movementState = BallMovementState.idle,
    this.coyoteTimer = 1.0,
    this.jumpBufferTimer = 0.0,
    this.hasJumped = true,
    this.jumpCutApplied = false,
  });

  /// Creates an initial resting ball state at the specified world position.
  factory BallState.initial(BounceVec2 spawnPosition, {double radius = BounceConfig.defaultBallRadius}) {
    return BallState(
      position: spawnPosition,
      radius: radius,
      coyoteTimer: 1.0,
      jumpBufferTimer: 0.0,
      hasJumped: true,
      jumpCutApplied: false,
    );
  }

  BallState copyWith({
    BounceVec2? position,
    BounceVec2? velocity,
    double? radius,
    double? rotation,
    double? angularVelocity,
    bool? isGrounded,
    double? squashX,
    double? squashY,
    BallMovementState? movementState,
    double? coyoteTimer,
    double? jumpBufferTimer,
    bool? hasJumped,
    bool? jumpCutApplied,
  }) {
    return BallState(
      position: position ?? this.position,
      velocity: velocity ?? this.velocity,
      radius: radius ?? this.radius,
      rotation: rotation ?? this.rotation,
      angularVelocity: angularVelocity ?? this.angularVelocity,
      isGrounded: isGrounded ?? this.isGrounded,
      squashX: squashX ?? this.squashX,
      squashY: squashY ?? this.squashY,
      movementState: movementState ?? this.movementState,
      coyoteTimer: coyoteTimer ?? this.coyoteTimer,
      jumpBufferTimer: jumpBufferTimer ?? this.jumpBufferTimer,
      hasJumped: hasJumped ?? this.hasJumped,
      jumpCutApplied: jumpCutApplied ?? this.jumpCutApplied,
    );
  }

  @override
  String toString() =>
      'BallState(pos: $position, vel: $velocity, grounded: $isGrounded, state: ${movementState.name})';
}

/// A solid rectangular obstacle or platform in 2D world space.
/// Uses axis-aligned bounding box (AABB) coordinate representations.
class RectPlatform {
  final double left;
  final double top;
  final double width;
  final double height;
  final double restitution;
  final double friction;
  final bool isOneWay;
  final bool isSpringboard;

  const RectPlatform({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.restitution = BounceConfig.defaultRestitution,
    this.friction = 0.2,
    this.isOneWay = false,
    this.isSpringboard = false,
  });

  /// Factory creating an AABB from (left, top, right, bottom) coordinates.
  factory RectPlatform.fromLTRB(
    double left,
    double top,
    double right,
    double bottom, {
    double restitution = BounceConfig.defaultRestitution,
    double friction = 0.2,
    bool isOneWay = false,
    bool isSpringboard = false,
  }) {
    return RectPlatform(
      left: left,
      top: top,
      width: right - left,
      height: bottom - top,
      restitution: restitution,
      friction: friction,
      isOneWay: isOneWay,
      isSpringboard: isSpringboard,
    );
  }

  /// Factory creating a dedicated high-bounce springboard / trampoline platform.
  factory RectPlatform.springboard(
    double left,
    double top,
    double right,
    double bottom, {
    double restitution = BounceConfig.springboardRestitution,
    double friction = 0.05,
  }) {
    return RectPlatform.fromLTRB(
      left,
      top,
      right,
      bottom,
      restitution: restitution,
      friction: friction,
      isSpringboard: true,
    );
  }

  double get right => left + width;
  double get bottom => top + height;
  BounceVec2 get center => BounceVec2(left + width / 2.0, top + height / 2.0);

  bool containsPoint(BounceVec2 point) {
    return point.x >= left &&
        point.x <= right &&
        point.y >= top &&
        point.y <= bottom;
  }

  @override
  String toString() =>
      'RectPlatform(L: ${left.toStringAsFixed(1)}, T: ${top.toStringAsFixed(1)}, W: ${width.toStringAsFixed(1)}, H: ${height.toStringAsFixed(1)}${isSpringboard ? ", spring" : ""}${isOneWay ? ", oneWay" : ""})';
}

/// Detailed result of a circle-to-obstacle collision query.
class CollisionResult {
  final bool hasCollision;
  final BounceVec2 normal;
  final double penetration;
  final BounceVec2 contactPoint;

  const CollisionResult({
    required this.hasCollision,
    this.normal = BounceVec2.zero,
    this.penetration = 0.0,
    this.contactPoint = BounceVec2.zero,
  });

  static const CollisionResult none = CollisionResult(hasCollision: false);

  @override
  String toString() =>
      'CollisionResult(hit: $hasCollision, normal: $normal, penetration: ${penetration.toStringAsFixed(2)})';
}
