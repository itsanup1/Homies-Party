import 'dart:math' as math;

/// A high-performance, immutable 2D vector for Bounce platformer physics.
/// Pure Dart with zero Flutter framework dependencies.
class BounceVec2 {
  final double x;
  final double y;

  const BounceVec2(this.x, this.y);

  static const BounceVec2 zero = BounceVec2(0.0, 0.0);

  BounceVec2 operator +(BounceVec2 other) =>
      BounceVec2(x + other.x, y + other.y);

  BounceVec2 operator -(BounceVec2 other) =>
      BounceVec2(x - other.x, y - other.y);

  BounceVec2 operator *(double scalar) =>
      BounceVec2(x * scalar, y * scalar);

  BounceVec2 operator /(double scalar) {
    if (scalar == 0.0) return BounceVec2.zero;
    return BounceVec2(x / scalar, y / scalar);
  }

  BounceVec2 operator -() => BounceVec2(-x, -y);

  double dot(BounceVec2 other) => x * other.x + y * other.y;

  double cross(BounceVec2 other) => x * other.y - y * other.x;

  double get lengthSquared => x * x + y * y;

  double get length => math.sqrt(lengthSquared);

  BounceVec2 normalized() {
    final len = length;
    if (len == 0.0) return BounceVec2.zero;
    return BounceVec2(x / len, y / len);
  }

  double distanceTo(BounceVec2 other) => (this - other).length;

  double distanceSquaredTo(BounceVec2 other) => (this - other).lengthSquared;

  BounceVec2 clamp(BounceVec2 min, BounceVec2 max) => BounceVec2(
        x.clamp(min.x, max.x),
        y.clamp(min.y, max.y),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BounceVec2 &&
          runtimeType == other.runtimeType &&
          x == other.x &&
          y == other.y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'BounceVec2(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)})';
}

