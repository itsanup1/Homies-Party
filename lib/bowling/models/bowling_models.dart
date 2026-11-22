import 'dart:math' as math;
import '../bowling_config.dart';

/// 3D Vector for simulation and 3D perspective mapping.
class Vector3 {
  final double x;
  final double y;
  final double z;

  const Vector3(this.x, this.y, this.z);

  static const Vector3 zero = Vector3(0, 0, 0);

  Vector3 operator +(Vector3 o) => Vector3(x + o.x, y + o.y, z + o.z);
  Vector3 operator -(Vector3 o) => Vector3(x - o.x, y - o.y, z - o.z);
  Vector3 operator *(double s) => Vector3(x * s, y * s, z * s);
  Vector3 operator /(double s) => Vector3(x / s, y / s, z / s);

  double dot(Vector3 o) => x * o.x + y * o.y + z * o.z;
  double get lengthSquared => x * x + y * y + z * z;
  double get length => math.sqrt(lengthSquared);

  Vector3 normalized() {
    final len = length;
    if (len < 1e-8) return Vector3.zero;
    return this / len;
  }

  double distanceTo(Vector3 o) => (this - o).length;
  double distance2D(Vector3 o) =>
      math.sqrt((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y));

  Vector3 copyWith({double? x, double? y, double? z}) =>
      Vector3(x ?? this.x, y ?? this.y, z ?? this.z);

  @override
  String toString() => 'Vector3(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)}, ${z.toStringAsFixed(1)})';
}

/// Represents an individual bowling pin in 3D coordinate space.
class BowlingPin {
  final int pinNumber; // 1 to 10
  final Vector3 initialPosition;
  Vector3 position;
  Vector3 velocity;
  double tiltAngle; // radians of tilt from upright
  double angularVelocity;
  bool isKnocked;
  bool isCleared;
  bool inGutter;

  BowlingPin({
    required this.pinNumber,
    required this.initialPosition,
    Vector3? position,
    Vector3? velocity,
    this.tiltAngle = 0.0,
    this.angularVelocity = 0.0,
    this.isKnocked = false,
    this.isCleared = false,
    this.inGutter = false,
  })  : position = position ?? initialPosition,
        velocity = velocity ?? Vector3.zero;

  void reset() {
    position = initialPosition;
    velocity = Vector3.zero;
    tiltAngle = 0.0;
    angularVelocity = 0.0;
    isKnocked = false;
    isCleared = false;
    inGutter = false;
  }

  BowlingPin clone() => BowlingPin(
        pinNumber: pinNumber,
        initialPosition: initialPosition,
        position: position,
        velocity: velocity,
        tiltAngle: tiltAngle,
        angularVelocity: angularVelocity,
        isKnocked: isKnocked,
        isCleared: isCleared,
        inGutter: inGutter,
      );
}

/// Helper to generate the regulation 10-pin triangle rack.
class PinRackGenerator {
  static List<BowlingPin> createInitialRack() {
    // Pin 1: Headpin at y = BowlingConfig.laneLength, x = 0
    // Pins 2, 3: Row 2 (y = +pinRowDistance, x = -pinSpacing/2, +pinSpacing/2)
    // Pins 4, 5, 6: Row 3 (y = +2*pinRowDistance, x = -pinSpacing, 0, +pinSpacing)
    // Pins 7, 8, 9, 10: Row 4 (y = +3*pinRowDistance, x = -1.5*pinSpacing, -0.5*pinSpacing, +0.5*pinSpacing, +1.5*pinSpacing)
    final baseY = BowlingConfig.laneLength;
    final rowDist = BowlingConfig.pinRowDistance;
    final halfSpace = BowlingConfig.pinSpacing / 2.0;
    final space = BowlingConfig.pinSpacing;

    return [
      // Pin 1 (Row 1)
      BowlingPin(
        pinNumber: 1,
        initialPosition: Vector3(0.0, baseY, 0.0),
      ),
      // Pins 2, 3 (Row 2)
      BowlingPin(
        pinNumber: 2,
        initialPosition: Vector3(-halfSpace, baseY + rowDist, 0.0),
      ),
      BowlingPin(
        pinNumber: 3,
        initialPosition: Vector3(halfSpace, baseY + rowDist, 0.0),
      ),
      // Pins 4, 5, 6 (Row 3)
      BowlingPin(
        pinNumber: 4,
        initialPosition: Vector3(-space, baseY + 2.0 * rowDist, 0.0),
      ),
      BowlingPin(
        pinNumber: 5,
        initialPosition: Vector3(0.0, baseY + 2.0 * rowDist, 0.0),
      ),
      BowlingPin(
        pinNumber: 6,
        initialPosition: Vector3(space, baseY + 2.0 * rowDist, 0.0),
      ),
      // Pins 7, 8, 9, 10 (Row 4)
      BowlingPin(
        pinNumber: 7,
        initialPosition: Vector3(-1.5 * space, baseY + 3.0 * rowDist, 0.0),
      ),
      BowlingPin(
        pinNumber: 8,
        initialPosition: Vector3(-0.5 * space, baseY + 3.0 * rowDist, 0.0),
      ),
      BowlingPin(
        pinNumber: 9,
        initialPosition: Vector3(0.5 * space, baseY + 3.0 * rowDist, 0.0),
      ),
      BowlingPin(
        pinNumber: 10,
        initialPosition: Vector3(1.5 * space, baseY + 3.0 * rowDist, 0.0),
      ),
    ];
  }
}

/// Represents the bowling ball in 3D coordinate space.
class BowlingBall {
  Vector3 position;
  Vector3 velocity;
  double spinHook; // -1.0 (left hook) to +1.0 (right hook)
  bool isRolling;
  bool inGutter;
  bool hasReachedEnd;

  BowlingBall({
    Vector3? position,
    Vector3? velocity,
    this.spinHook = 0.0,
    this.isRolling = false,
    this.inGutter = false,
    this.hasReachedEnd = false,
  })  : position = position ??
            const Vector3(0.0, BowlingConfig.ballStartZ, 0.0),
        velocity = velocity ?? Vector3.zero;

  void reset({double startX = 0.0}) {
    position = Vector3(startX, BowlingConfig.ballStartZ, 0.0);
    velocity = Vector3.zero;
    spinHook = 0.0;
    isRolling = false;
    inGutter = false;
    hasReachedEnd = false;
  }
}

/// Represents one bowling frame (Frames 1-4).
class BowlingFrame {
  final int frameIndex; // 0 to 3 (Frames 1 to 4)
  int? roll1;
  int? roll2;
  int? roll3; // Only available in 4th frame (bonus rolls)
  int? frameScore;
  int? cumulativeScore;

  BowlingFrame({
    required this.frameIndex,
    this.roll1,
    this.roll2,
    this.roll3,
    this.frameScore,
    this.cumulativeScore,
  });

  bool get isStrike => roll1 == 10;
  bool get isSpare => !isStrike && roll1 != null && roll2 != null && (roll1! + roll2! == 10);
  bool get isOpen => roll1 != null && roll2 != null && !isStrike && !isSpare;

  bool get isCompleted {
    if (frameIndex < BowlingConfig.totalFrames - 1) {
      // Frames 1-3
      if (isStrike) return true;
      return roll1 != null && roll2 != null;
    } else {
      // Final Frame (Frame 4)
      if (roll1 == null) return false;
      if (roll2 == null) return false;
      if (roll1 == 10 || (roll1! + roll2! == 10)) {
        // Strike or spare earns roll3
        return roll3 != null;
      }
      return true;
    }
  }

  BowlingFrame clone() => BowlingFrame(
        frameIndex: frameIndex,
        roll1: roll1,
        roll2: roll2,
        roll3: roll3,
        frameScore: frameScore,
        cumulativeScore: cumulativeScore,
      );
}

/// Represents a bowling player in the match.
class BowlingPlayer {
  final String id;
  final String name;
  final bool isComputer;
  final List<BowlingFrame> frames;

  BowlingPlayer({
    required this.id,
    required this.name,
    this.isComputer = false,
    List<BowlingFrame>? frames,
  }) : frames = frames ??
            List.generate(
              BowlingConfig.totalFrames,
              (i) => BowlingFrame(frameIndex: i),
            );

  int get totalScore {
    for (int i = frames.length - 1; i >= 0; i--) {
      if (frames[i].cumulativeScore != null) {
        return frames[i].cumulativeScore!;
      }
    }
    return 0;
  }

  int get strikesCount => frames.where((f) => f.isStrike).length;
  int get sparesCount => frames.where((f) => f.isSpare).length;
}
