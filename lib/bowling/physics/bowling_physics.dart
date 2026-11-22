import 'dart:math' as math;
import '../bowling_config.dart';
import '../models/bowling_models.dart';

/// Pure Dart deterministic 3D physics simulator for ball roll, gutter falls,
/// ball-pin impacts, and pin-to-pin chain reactions.
class BowlingPhysics {
  const BowlingPhysics._();

  /// Steps the simulation forward by [dt] seconds using [subSteps] for high-speed stability.
  static void step(
    BowlingBall ball,
    List<BowlingPin> pins,
    double dt, {
    int subSteps = 3,
  }) {
    final subDt = dt / subSteps;
    for (int s = 0; s < subSteps; s++) {
      _simulateSubStep(ball, pins, subDt);
    }
  }

  static void _simulateSubStep(
    BowlingBall ball,
    List<BowlingPin> pins,
    double dt,
  ) {
    if (ball.isRolling && !ball.hasReachedEnd) {
      _updateBall(ball, dt);
      if (!ball.inGutter) {
        _checkBallPinCollisions(ball, pins);
      }
    }

    _updatePins(pins, dt);
    _checkPinPinCollisions(pins);
  }

  static void _updateBall(BowlingBall ball, double dt) {
    // Check gutter condition
    if (!ball.inGutter) {
      if (ball.position.x.abs() > BowlingConfig.laneHalfWidth) {
        ball.inGutter = true;
        // Lock ball into the gutter channel
        final gutterCenterSign = ball.position.x > 0 ? 1.0 : -1.0;
        final gutterX = gutterCenterSign *
            (BowlingConfig.laneHalfWidth + BowlingConfig.gutterWidth / 2.0);
        ball.position = Vector3(gutterX, ball.position.y, -BowlingConfig.gutterDepth);
        ball.velocity = Vector3(0.0, ball.velocity.y, 0.0);
      } else {
        // Backend hook curve effect: builds up non-linearly as ball travels past arrows
        final laneProgress = (ball.position.y / BowlingConfig.laneLength).clamp(0.0, 1.0);
        final hookFactor = ball.spinHook *
            BowlingConfig.hookDriftMultiplier *
            (laneProgress * laneProgress);

        final newVx = ball.velocity.x + hookFactor * dt;
        ball.velocity = Vector3(newVx, ball.velocity.y, ball.velocity.z);
      }
    }

    // Apply rolling friction
    final frictionDecel = BowlingConfig.laneFriction * ball.velocity.y;
    final newVy = math.max(0.0, ball.velocity.y - frictionDecel * dt);
    ball.velocity = Vector3(ball.velocity.x, newVy, ball.velocity.z);

    // Integrate position
    ball.position = ball.position + ball.velocity * dt;

    // Check if ball reached pit or end of pin deck
    if (ball.position.y > BowlingConfig.laneLength + BowlingConfig.pitLength) {
      ball.hasReachedEnd = true;
      ball.isRolling = false;
    }
  }

  static void _checkBallPinCollisions(BowlingBall ball, List<BowlingPin> pins) {
    final collisionDist = BowlingConfig.ballRadius + BowlingConfig.pinBaseRadius;
    final collisionDistSq = collisionDist * collisionDist;

    for (final pin in pins) {
      if (pin.isCleared || pin.inGutter) continue;

      final dx = pin.position.x - ball.position.x;
      final dy = pin.position.y - ball.position.y;
      final distSq = dx * dx + dy * dy;

      if (distSq < collisionDistSq && distSq > 1e-4) {
        final dist = math.sqrt(distSq);
        final nx = dx / dist;
        final ny = dy / dist;

        // Relative velocity along collision normal
        final relVel = (ball.velocity.x - pin.velocity.x) * nx +
            (ball.velocity.y - pin.velocity.y) * ny;

        if (relVel > 0) {
          // Ball is moving towards the pin
          final m1 = BowlingConfig.ballMass;
          final m2 = BowlingConfig.pinMass;
          final restitution = BowlingConfig.ballPinRestitution;

          final impulse = (1.0 + restitution) * relVel / (1.0 / m1 + 1.0 / m2);

          // Update pin velocity & knock status
          final pinImpulseVx = (impulse / m2) * nx;
          final pinImpulseVy = (impulse / m2) * ny;

          pin.velocity = Vector3(
            pin.velocity.x + pinImpulseVx,
            pin.velocity.y + pinImpulseVy,
            0.0,
          );
          pin.angularVelocity = math.min(18.0, pin.velocity.length / 14.0);
          pin.isKnocked = true;

          // Ball slightly deflects and loses some momentum
          final ballImpulseVx = -(impulse / m1) * nx;
          final ballImpulseVy = -(impulse / m1) * ny;

          ball.velocity = Vector3(
            ball.velocity.x + ballImpulseVx * 0.4,
            ball.velocity.y + ballImpulseVy * 0.4,
            ball.velocity.z,
          );
        }
      }
    }
  }

  static void _checkPinPinCollisions(List<BowlingPin> pins) {
    for (int i = 0; i < pins.length; i++) {
      final p1 = pins[i];
      if (p1.isCleared) continue;

      for (int j = i + 1; j < pins.length; j++) {
        final p2 = pins[j];
        if (p2.isCleared) continue;

        // At least one pin must be moving or knocked to trigger a chain reaction
        if (!p1.isKnocked && !p2.isKnocked) continue;

        final dx = p2.position.x - p1.position.x;
        final dy = p2.position.y - p1.position.y;
        final distSq = dx * dx + dy * dy;

        // Tumbling pins sweep a much wider collision radius than static upright bases
        final r1 = p1.isKnocked
            ? BowlingConfig.pinHeight * 0.42
            : BowlingConfig.pinBaseRadius;
        final r2 = p2.isKnocked
            ? BowlingConfig.pinHeight * 0.42
            : BowlingConfig.pinBaseRadius;
        final collisionDist = r1 + r2;
        final collisionDistSq = collisionDist * collisionDist;

        if (distSq < collisionDistSq && distSq > 1e-4) {
          final dist = math.sqrt(distSq);
          final nx = dx / dist;
          final ny = dy / dist;

          final relVel = (p1.velocity.x - p2.velocity.x) * nx +
              (p1.velocity.y - p2.velocity.y) * ny;

          if (relVel > 0) {
            final e = BowlingConfig.pinPinRestitution;
            final impulse = (1.0 + e) * relVel * 0.55;

            p1.velocity = Vector3(
              p1.velocity.x - impulse * nx,
              p1.velocity.y - impulse * ny,
              0.0,
            );
            p2.velocity = Vector3(
              p2.velocity.x + impulse * nx,
              p2.velocity.y + impulse * ny,
              0.0,
            );

            p1.isKnocked = true;
            p2.isKnocked = true;
            p1.angularVelocity = math.max(p1.angularVelocity, 7.5);
            p2.angularVelocity = math.max(p2.angularVelocity, 7.5);
          }
        }
      }
    }
  }

  static void _updatePins(List<BowlingPin> pins, double dt) {
    for (final pin in pins) {
      if (pin.isCleared) continue;

      if (pin.isKnocked) {
        // Tumble angle progresses towards pi/2 (flat)
        if (pin.tiltAngle < math.pi / 2.0) {
          pin.tiltAngle = math.min(
            math.pi / 2.0,
            pin.tiltAngle + pin.angularVelocity * dt,
          );
        }

        // Kinetic friction slows pin sliding
        final speed = pin.velocity.length;
        if (speed > 1.0) {
          final decel = BowlingConfig.pinFriction * BowlingConfig.gravity * dt;
          final newSpeed = math.max(0.0, speed - decel);
          pin.velocity = pin.velocity.normalized() * newSpeed;
        } else {
          pin.velocity = Vector3.zero;
          pin.angularVelocity = 0.0;
        }

        // Integrate position
        pin.position = pin.position + pin.velocity * dt;

        // Check if pin fell into gutter
        if (pin.position.x.abs() > BowlingConfig.laneHalfWidth) {
          pin.inGutter = true;
        }
      } else {
        // Check if upright pin was displaced far enough to tip over
        final distFromStart = pin.position.distance2D(pin.initialPosition);
        if (distFromStart > BowlingConfig.pinDisplacementThreshold) {
          pin.isKnocked = true;
          pin.tiltAngle = math.pi / 3.0;
        }
      }
    }
  }

  /// Determines whether the current roll has settled (ball done and pins at rest).
  static bool isRollSettled(BowlingBall ball, List<BowlingPin> pins) {
    if (ball.isRolling && !ball.hasReachedEnd) return false;

    for (final pin in pins) {
      if (pin.isCleared) continue;
      if (pin.isKnocked && pin.velocity.length > 3.0) {
        return false;
      }
    }
    return true;
  }

  /// Counts standing pins (not knocked, not tilted past threshold, not in gutter).
  static int countStandingPins(List<BowlingPin> pins) {
    int count = 0;
    for (final pin in pins) {
      if (isPinStanding(pin)) {
        count++;
      }
    }
    return count;
  }

  /// Checks if an individual pin is still standing.
  static bool isPinStanding(BowlingPin pin) {
    if (pin.isCleared || pin.inGutter || pin.isKnocked) return false;
    if (pin.tiltAngle > BowlingConfig.pinKnockAngleThreshold) return false;
    final dist = pin.position.distance2D(pin.initialPosition);
    if (dist > BowlingConfig.pinDisplacementThreshold) return false;
    return true;
  }

  /// Clears knocked pins off the deck, leaving only standing pins upright at their spots.
  static void clearKnockedPins(List<BowlingPin> pins) {
    for (final pin in pins) {
      if (!isPinStanding(pin)) {
        pin.isCleared = true;
      } else {
        // Return standing pin to exact upright position
        pin.position = pin.initialPosition;
        pin.velocity = Vector3.zero;
        pin.tiltAngle = 0.0;
        pin.angularVelocity = 0.0;
        pin.isKnocked = false;
      }
    }
  }
}
