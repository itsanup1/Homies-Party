import 'dart:math' as math;

import '../bounce_config.dart';
import '../bounce_vec2.dart';
import '../models/bounce_models.dart';

/// Pure Dart 2D kinematics and collision physics solver for the Bounce platformer.
/// Completely decoupled from Flutter framework and rendering widgets.
class BouncePhysics {
  const BouncePhysics();

  /// Detects collision between a circle (center, radius) and an axis-aligned rectangular platform.
  /// Supports solid bounding boxes and pass-through one-way platforms.
  /// Returns a [CollisionResult] containing penetration depth, surface normal, and contact point.
  CollisionResult checkCircleAABB(
    BounceVec2 center,
    double radius,
    RectPlatform box, {
    BounceVec2 velocity = BounceVec2.zero,
  }) {
    if (box.isOneWay) {
      // One-way platform: only collides from above when falling or landing.
      // 1. If ball is ascending (velocity.y < 0), it passes through unimpeded.
      if (velocity.y < 0.0) {
        return CollisionResult.none;
      }

      // 2. Ball center must be above the platform's top surface.
      if (center.y > box.top) {
        return CollisionResult.none;
      }

      // 3. Must be horizontally overlapping the platform bounds.
      if (center.x + radius < box.left || center.x - radius > box.right) {
        return CollisionResult.none;
      }

      // 4. Check if bottom edge of the circle penetrates the top line.
      final distY = box.top - center.y;
      if (distY <= radius && distY >= 0.0) {
        final penetration = radius - distY;
        final closestX = center.x.clamp(box.left, box.right);
        return CollisionResult(
          hasCollision: true,
          normal: const BounceVec2(0.0, -1.0),
          penetration: penetration,
          contactPoint: BounceVec2(closestX, box.top),
        );
      }
      return CollisionResult.none;
    }

    // Standard Solid AABB Box Collision
    // 1. Clamp circle center to the bounding box to find the closest point Q
    final closestX = center.x.clamp(box.left, box.right);
    final closestY = center.y.clamp(box.top, box.bottom);
    final closest = BounceVec2(closestX, closestY);

    final diff = center - closest;
    final distSq = diff.lengthSquared;

    // 2. Check if circle center is strictly inside the box (penetrated deep)
    if (closestX == center.x && closestY == center.y) {
      final dLeft = center.x - box.left;
      final dRight = box.right - center.x;
      final dTop = center.y - box.top;
      final dBottom = box.bottom - center.y;

      final minD = math.min(math.min(dLeft, dRight), math.min(dTop, dBottom));

      if (minD == dTop) {
        return CollisionResult(
          hasCollision: true,
          normal: const BounceVec2(0.0, -1.0),
          penetration: radius + dTop,
          contactPoint: BounceVec2(center.x, box.top),
        );
      } else if (minD == dBottom) {
        return CollisionResult(
          hasCollision: true,
          normal: const BounceVec2(0.0, 1.0),
          penetration: radius + dBottom,
          contactPoint: BounceVec2(center.x, box.bottom),
        );
      } else if (minD == dLeft) {
        return CollisionResult(
          hasCollision: true,
          normal: const BounceVec2(-1.0, 0.0),
          penetration: radius + dLeft,
          contactPoint: BounceVec2(box.left, center.y),
        );
      } else {
        return CollisionResult(
          hasCollision: true,
          normal: const BounceVec2(1.0, 0.0),
          penetration: radius + dRight,
          contactPoint: BounceVec2(box.right, center.y),
        );
      }
    }

    // 3. Circle center is outside the box. Check if distance to closest point < radius
    if (distSq < radius * radius) {
      final dist = math.sqrt(distSq);
      final normal = dist > 0.0 ? diff / dist : const BounceVec2(0.0, -1.0);
      final penetration = radius - dist;

      return CollisionResult(
        hasCollision: true,
        normal: normal,
        penetration: penetration,
        contactPoint: closest,
      );
    }

    return CollisionResult.none;
  }

  /// Advances the ball's physics simulation over [dt] seconds using stable fixed sub-stepping.
  ///
  /// Integrates coyote time, jump input buffering, variable jump height damping,
  /// airborne momentum balancing, springboard trampolines, and one-way platform mechanics.
  BallState update(
    BallState state,
    List<RectPlatform> platforms, {
    double horizontalInput = 0.0,
    bool jumpPressed = false,
    double dt = 1.0 / 60.0,
    void Function(RectPlatform platform)? onPlatformHit,
    void Function()? onJumpInitiated,
  }) {
    // Clamp frame delta time to prevent spiral-of-death on large pause lags
    final clampedDt = dt.clamp(0.001, BounceConfig.maxFrameDelta);

    // Fixed sub-stepping: split delta time into micro-steps at ~120 Hz
    final numSubSteps = math.max(1, (clampedDt / BounceConfig.fixedSubStepDt).round());
    final subDt = clampedDt / numSubSteps;

    BounceVec2 pos = state.position;
    BounceVec2 vel = state.velocity;
    bool isGrounded = state.isGrounded;
    double rotation = state.rotation;
    double squashX = state.squashX;
    double squashY = state.squashY;
    double coyoteTimer = state.coyoteTimer;
    double jumpBufferTimer = state.jumpBufferTimer;
    bool hasJumped = state.hasJumped;
    bool jumpCutApplied = state.jumpCutApplied;

    for (int step = 0; step < numSubSteps; step++) {
      // 1. Advance Coyote Time & Jump Buffer Timers
      if (isGrounded) {
        coyoteTimer = 0.0;
        hasJumped = false;
        jumpCutApplied = false;
      } else {
        coyoteTimer += subDt;
      }

      if (jumpPressed) {
        jumpBufferTimer = BounceConfig.jumpBufferTime;
      } else {
        jumpBufferTimer = math.max(0.0, jumpBufferTimer - subDt);
      }

      // 2. Process Jump Initiation (Grounded OR within Coyote Time window)
      final canJump = isGrounded || (coyoteTimer <= BounceConfig.coyoteTime && !hasJumped);
      final wantsJump = jumpPressed || jumpBufferTimer > 0.0;
      bool justJumpedThisStep = false;

      if (canJump && wantsJump) {
        vel = BounceVec2(vel.x, BounceConfig.jumpImpulse);
        isGrounded = false;
        hasJumped = true;
        justJumpedThisStep = true;
        coyoteTimer = BounceConfig.coyoteTime + 1.0; // Consume coyote window
        jumpBufferTimer = 0.0; // Consume jump buffer
        squashY = 1.18;
        squashX = 1.0 / squashY;
        onJumpInitiated?.call();
      }

      // 3. Process Variable Jump Height (releasing jump cuts upward velocity early)
      if (!justJumpedThisStep &&
          !isGrounded &&
          vel.y < -120.0 &&
          !jumpPressed &&
          !jumpCutApplied &&
          hasJumped) {
        vel = BounceVec2(vel.x, vel.y * BounceConfig.jumpCutMultiplier);
        jumpCutApplied = true;
      }

      // 4. Process Horizontal Acceleration & Friction / Air Drag
      final rollAccel = isGrounded
          ? BounceConfig.rollAcceleration
          : (BounceConfig.rollAcceleration * BounceConfig.airAccelerationMultiplier);

      if (horizontalInput < -0.05) {
        // Accelerating Left
        final newVx = math.max(
          -BounceConfig.maxHorizontalSpeed,
          vel.x - rollAccel * subDt * horizontalInput.abs(),
        );
        vel = BounceVec2(newVx, vel.y);
      } else if (horizontalInput > 0.05) {
        // Accelerating Right
        final newVx = math.min(
          BounceConfig.maxHorizontalSpeed,
          vel.x + rollAccel * subDt * horizontalInput,
        );
        vel = BounceVec2(newVx, vel.y);
      } else {
        // No input: apply ground rolling friction or air drag
        if (isGrounded) {
          final frictionDamping = 1.0 / (1.0 + BounceConfig.groundFriction * subDt);
          var newVx = vel.x * frictionDamping;
          if (newVx.abs() < 2.0) newVx = 0.0;
          vel = BounceVec2(newVx, vel.y);
        } else {
          final airDamping = 1.0 / (1.0 + BounceConfig.airDrag * subDt);
          vel = BounceVec2(vel.x * airDamping, vel.y);
        }
      }

      // 5. Apply Gravity
      final newVy = (vel.y + BounceConfig.gravity * subDt)
          .clamp(-1200.0, BounceConfig.terminalVelocity);
      vel = BounceVec2(vel.x, newVy);

      // 6. Integrate Position
      pos = pos + vel * subDt;

      // 7. Detect and Resolve Collisions
      bool groundedThisSubStep = false;

      for (final platform in platforms) {
        final col = checkCircleAABB(pos, state.radius, platform, velocity: vel);
        if (!col.hasCollision) continue;

        // Displace position out of penetration along surface normal
        pos = pos + col.normal * col.penetration;

        // Relative velocity along collision normal
        final normalVel = vel.dot(col.normal);

        // Only react if velocity is directing into the surface
        if (normalVel < 0.0) {
          final velNormal = col.normal * normalVel;
          final velTangent = vel - velNormal;

          // Tangential friction damping per sub-step
          final tangentialDamping = math.max(0.0, 1.0 - platform.friction * 5.0 * subDt);
          final updatedTangent = velTangent * tangentialDamping;

          // Check if surface is a walkable floor / top landing (normal points predominantly upward)
          if (col.normal.y < -0.7) {
            if (platform.isSpringboard) {
              // High-impulse springboard / trampoline bounce
              final springSpeed = math.max(
                BounceConfig.springboardImpulse.abs(),
                normalVel.abs() * platform.restitution,
              );
              vel = updatedTangent + col.normal * springSpeed;
              squashX = 1.35;
              squashY = 0.74;
              groundedThisSubStep = false;
              coyoteTimer = BounceConfig.coyoteTime + 1.0;
              hasJumped = false; // Environmental bounce, not player jump (immune to jump cut)
              jumpCutApplied = false;
              onPlatformHit?.call(platform);
            } else if (jumpPressed || jumpBufferTimer > 0.0) {
              // Buffered jump executes immediately upon touchdown!
              vel = BounceVec2(updatedTangent.x, BounceConfig.jumpImpulse);
              squashY = 1.18;
              squashX = 1.0 / squashY;
              groundedThisSubStep = false;
              hasJumped = true;
              coyoteTimer = BounceConfig.coyoteTime + 1.0;
              jumpBufferTimer = 0.0;
              jumpCutApplied = false;
              onJumpInitiated?.call();
            } else if (normalVel.abs() > BounceConfig.minBounceVelocity) {
              // Normal elastic bounce
              final bounceVel = -normalVel * platform.restitution;
              vel = updatedTangent + col.normal * bounceVel;

              // Dynamic squash proportional to impact force
              final squashFactor = (1.0 + (normalVel.abs() / 1100.0).clamp(0.0, 0.45));
              squashX = squashFactor;
              squashY = 1.0 / squashFactor;
              groundedThisSubStep = false;
            } else {
              // Below bounce threshold: rest firmly on floor
              vel = BounceVec2(updatedTangent.x, 0.0);
              groundedThisSubStep = true;
              jumpCutApplied = false;
            }
          } else {
            // Wall or ceiling collision: bounce with surface restitution
            final bounceVel = -normalVel * platform.restitution;
            vel = updatedTangent + col.normal * bounceVel;
          }
        } else if (col.normal.y < -0.7 &&
            vel.y.abs() < BounceConfig.minBounceVelocity &&
            !platform.isSpringboard) {
          groundedThisSubStep = true;
        }
      }

      isGrounded = groundedThisSubStep;

      // 8. Update Angular Rotation
      final angularVelocity = isGrounded
          ? (vel.x / state.radius)
          : (vel.x / state.radius * 0.4);
      rotation += angularVelocity * subDt;

      // 9. Relax Squash & Stretch towards 1.0
      squashX += (1.0 - squashX) * math.min(1.0, BounceConfig.squashRelaxationRate * subDt);
      squashY += (1.0 - squashY) * math.min(1.0, BounceConfig.squashRelaxationRate * subDt);
    }

    // 10. Determine Movement State
    BallMovementState movementState;
    if (!isGrounded) {
      if (vel.y < -40.0) {
        movementState = BallMovementState.jumping;
      } else if (vel.y > 40.0) {
        movementState = BallMovementState.falling;
      } else {
        movementState = BallMovementState.bouncing;
      }
    } else {
      if (vel.x < -10.0) {
        movementState = BallMovementState.rollingLeft;
      } else if (vel.x > 10.0) {
        movementState = BallMovementState.rollingRight;
      } else {
        movementState = BallMovementState.idle;
      }
    }

    return state.copyWith(
      position: pos,
      velocity: vel,
      rotation: rotation,
      angularVelocity: isGrounded ? (vel.x / state.radius) : 0.0,
      isGrounded: isGrounded,
      squashX: squashX,
      squashY: squashY,
      movementState: movementState,
      coyoteTimer: coyoteTimer,
      jumpBufferTimer: jumpBufferTimer,
      hasJumped: hasJumped,
      jumpCutApplied: jumpCutApplied,
    );
  }
}
