import 'package:flutter_test/flutter_test.dart';
import 'package:classic_ludo/bounce/bounce_config.dart';
import 'package:classic_ludo/bounce/bounce_vec2.dart';
import 'package:classic_ludo/bounce/models/bounce_models.dart';
import 'package:classic_ludo/bounce/physics/bounce_physics.dart';

void main() {
  const physics = BouncePhysics();

  group('BounceVec2 Unit Tests', () {
    test('vector arithmetic operations', () {
      const v1 = BounceVec2(10.0, 20.0);
      const v2 = BounceVec2(4.0, 5.0);

      expect(v1 + v2, const BounceVec2(14.0, 25.0));
      expect(v1 - v2, const BounceVec2(6.0, 15.0));
      expect(v1 * 2.0, const BounceVec2(20.0, 40.0));
      expect(v1 / 2.0, const BounceVec2(5.0, 10.0));
      expect(v1 / 0.0, BounceVec2.zero);
      expect(-v1, const BounceVec2(-10.0, -20.0));
    });

    test('dot, cross, length and normalization', () {
      const v = BounceVec2(3.0, 4.0);
      expect(v.lengthSquared, 25.0);
      expect(v.length, 5.0);

      final norm = v.normalized();
      expect(norm.x, closeTo(0.6, 0.001));
      expect(norm.y, closeTo(0.8, 0.001));
      expect(norm.length, closeTo(1.0, 0.001));

      expect(BounceVec2.zero.normalized(), BounceVec2.zero);

      const v1 = BounceVec2(1.0, 0.0);
      const v2 = BounceVec2(0.0, 1.0);
      expect(v1.dot(v2), 0.0);
      expect(v1.cross(v2), 1.0);
    });

    test('distance, clamp and equality', () {
      const p1 = BounceVec2(0.0, 0.0);
      const p2 = BounceVec2(3.0, 4.0);
      expect(p1.distanceTo(p2), 5.0);
      expect(p1.distanceSquaredTo(p2), 25.0);

      const clamped = BounceVec2(150.0, -50.0);
      final res = clamped.clamp(const BounceVec2(0.0, 0.0), const BounceVec2(100.0, 100.0));
      expect(res, const BounceVec2(100.0, 0.0));

      expect(const BounceVec2(5.0, 5.0) == const BounceVec2(5.0, 5.0), isTrue);
      expect(const BounceVec2(5.0, 5.0).hashCode, const BounceVec2(5.0, 5.0).hashCode);
    });
  });

  group('Models & Platform Bounds', () {
    test('RectPlatform LTRB and containment', () {
      final plat = RectPlatform.fromLTRB(100.0, 200.0, 300.0, 250.0);
      expect(plat.left, 100.0);
      expect(plat.top, 200.0);
      expect(plat.right, 300.0);
      expect(plat.bottom, 250.0);
      expect(plat.width, 200.0);
      expect(plat.height, 50.0);
      expect(plat.center, const BounceVec2(200.0, 225.0));

      expect(plat.containsPoint(const BounceVec2(150.0, 220.0)), isTrue);
      expect(plat.containsPoint(const BounceVec2(50.0, 220.0)), isFalse);
    });

    test('BallState copyWith and initial factory', () {
      final initial = BallState.initial(const BounceVec2(50.0, 50.0));
      expect(initial.position, const BounceVec2(50.0, 50.0));
      expect(initial.radius, BounceConfig.defaultBallRadius);
      expect(initial.isGrounded, isFalse);
      expect(initial.movementState, BallMovementState.idle);

      final modified = initial.copyWith(
        velocity: const BounceVec2(120.0, -300.0),
        isGrounded: true,
        movementState: BallMovementState.rollingRight,
      );
      expect(modified.velocity, const BounceVec2(120.0, -300.0));
      expect(modified.isGrounded, isTrue);
      expect(modified.movementState, BallMovementState.rollingRight);
    });
  });

  group('Circle-to-AABB Collision Detection', () {
    final floor = RectPlatform.fromLTRB(0.0, 300.0, 500.0, 350.0);

    test('no collision when far above platform', () {
      final res = physics.checkCircleAABB(const BounceVec2(200.0, 100.0), 18.0, floor);
      expect(res.hasCollision, isFalse);
    });

    test('detects top landing collision with upward normal', () {
      // Circle center at y = 290 (penetrating top surface at y = 300 by 8px for radius 18)
      final res = physics.checkCircleAABB(const BounceVec2(200.0, 290.0), 18.0, floor);
      expect(res.hasCollision, isTrue);
      expect(res.normal.x, 0.0);
      expect(res.normal.y, -1.0); // Normal points upward out of floor
      expect(res.penetration, closeTo(8.0, 0.01));
    });

    test('detects vertical wall collision with horizontal normal', () {
      final wall = RectPlatform.fromLTRB(400.0, 100.0, 450.0, 400.0);
      // Ball approaching from left at x = 390
      final res = physics.checkCircleAABB(const BounceVec2(390.0, 200.0), 18.0, wall);
      expect(res.hasCollision, isTrue);
      expect(res.normal.x, -1.0); // Points left out of wall
      expect(res.normal.y, 0.0);
      expect(res.penetration, closeTo(8.0, 0.01));
    });

    test('detects ceiling collision with downward normal', () {
      final ceiling = RectPlatform.fromLTRB(0.0, 50.0, 500.0, 100.0);
      // Ball jumping into ceiling from below at y = 110
      final res = physics.checkCircleAABB(const BounceVec2(200.0, 110.0), 18.0, ceiling);
      expect(res.hasCollision, isTrue);
      expect(res.normal.x, 0.0);
      expect(res.normal.y, 1.0); // Points down out of ceiling
      expect(res.penetration, closeTo(8.0, 0.01));
    });

    test('deep penetration inside box correctly chooses shortest escape normal', () {
      // Center at 200, 305 (5px below top of floor at y = 300)
      final res = physics.checkCircleAABB(const BounceVec2(200.0, 305.0), 18.0, floor);
      expect(res.hasCollision, isTrue);
      expect(res.normal.y, -1.0); // Shortest escape is up
      expect(res.penetration, closeTo(23.0, 0.01)); // 18 + 5
    });
  });

  group('Kinematics, Movement & Simulation Loop', () {
    final floor = RectPlatform.fromLTRB(0.0, 400.0, 800.0, 450.0);

    test('gravity accelerates ball downward in free fall', () {
      var state = BallState.initial(const BounceVec2(200.0, 100.0));
      state = physics.update(state, [], dt: 0.1);

      expect(state.velocity.y, greaterThan(100.0)); // Accelerated by gravity
      expect(state.position.y, greaterThan(100.0));
      expect(state.isGrounded, isFalse);
    });

    test('ball falls and comes to rest on floor', () {
      var state = BallState.initial(const BounceVec2(200.0, 350.0));

      // Simulate 1.5 seconds of dropping onto floor
      for (int i = 0; i < 90; i++) {
        state = physics.update(state, [floor], dt: 1.0 / 60.0);
      }

      // Ball center should rest at floor.top - radius = 400 - 18 = 382
      expect(state.position.y, closeTo(382.0, 0.5));
      expect(state.velocity.y.abs(), lessThan(1.0));
      expect(state.isGrounded, isTrue);
      expect(state.movementState, BallMovementState.idle);
    });

    test('jump impulse launches ball into air when grounded', () {
      // Start ball at rest on floor
      var state = BallState(
        position: const BounceVec2(200.0, 382.0),
        isGrounded: true,
      );

      // Press jump
      state = physics.update(state, [floor], jumpPressed: true, dt: 1.0 / 60.0);

      expect(state.velocity.y, lessThan(-300.0)); // Negative is upward
      expect(state.isGrounded, isFalse);
      expect(state.movementState, BallMovementState.jumping);
    });

    test('cannot jump when mid-air (no double jump)', () {
      // Mid-air state
      var state = BallState(
        position: const BounceVec2(200.0, 200.0),
        velocity: const BounceVec2(0.0, 50.0),
        isGrounded: false,
      );

      // Press jump while in air
      state = physics.update(state, [floor], jumpPressed: true, dt: 1.0 / 60.0);

      // Velocity should continue downwards with gravity, not gain jump impulse
      expect(state.velocity.y, greaterThan(50.0));
      expect(state.isGrounded, isFalse);
    });

    test('horizontal input accelerates ball left and right up to maxHorizontalSpeed', () {
      var state = BallState(
        position: const BounceVec2(200.0, 382.0),
        isGrounded: true,
      );

      // Accelerate Right for 1.0 second
      for (int i = 0; i < 60; i++) {
        state = physics.update(state, [floor], horizontalInput: 1.0, dt: 1.0 / 60.0);
      }
      expect(state.velocity.x, closeTo(BounceConfig.maxHorizontalSpeed, 5.0));
      expect(state.velocity.x, lessThanOrEqualTo(BounceConfig.maxHorizontalSpeed));
      expect(state.movementState, BallMovementState.rollingRight);

      // Accelerate Left for 1.5 seconds
      for (int i = 0; i < 90; i++) {
        state = physics.update(state, [floor], horizontalInput: -1.0, dt: 1.0 / 60.0);
      }
      expect(state.velocity.x, closeTo(-BounceConfig.maxHorizontalSpeed, 5.0));
      expect(state.velocity.x, greaterThanOrEqualTo(-BounceConfig.maxHorizontalSpeed));
      expect(state.movementState, BallMovementState.rollingLeft);
    });

    test('releasing horizontal input brings ball to a stop via ground friction', () {
      var state = BallState(
        position: const BounceVec2(200.0, 382.0),
        velocity: const BounceVec2(200.0, 0.0),
        isGrounded: true,
      );

      // Simulate with no input
      for (int i = 0; i < 60; i++) {
        state = physics.update(state, [floor], horizontalInput: 0.0, dt: 1.0 / 60.0);
      }

      expect(state.velocity.x, 0.0);
      expect(state.movementState, BallMovementState.idle);
    });

    test('wall halts horizontal penetration and rebounds', () {
      final wall = RectPlatform.fromLTRB(500.0, 200.0, 550.0, 400.0);
      var state = BallState(
        position: const BounceVec2(470.0, 382.0),
        velocity: const BounceVec2(200.0, 0.0),
        isGrounded: true,
      );

      // Move into wall
      for (int i = 0; i < 15; i++) {
        state = physics.update(state, [floor, wall], horizontalInput: 1.0, dt: 1.0 / 60.0);
      }

      // Ball center must not penetrate past wall.left - radius = 500 - 18 = 482
      expect(state.position.x, lessThanOrEqualTo(482.0 + 0.1));
    });

    test('sub-stepping prevents tunneling through thin platforms at high velocity', () {
      // Thin 8px platform at y = 300
      final thinFloor = RectPlatform.fromLTRB(0.0, 300.0, 500.0, 308.0);

      // High downward velocity (700 px/s) approaching from y = 280
      var state = BallState(
        position: const BounceVec2(200.0, 270.0),
        velocity: const BounceVec2(0.0, 700.0),
        isGrounded: false,
      );

      // Large frame delta (e.g. dt = 0.04s, which without sub-stepping would jump 28px and tunnel)
      state = physics.update(state, [thinFloor], dt: 0.04);

      // Ball should have collided with thinFloor and bounced upward or landed above it
      expect(state.position.y, lessThanOrEqualTo(thinFloor.top - state.radius + 1.0));
      expect(state.velocity.y, lessThan(0.0)); // Bounced upward
    });

    test('high velocity impact triggers squash and stretch', () {
      // Ball at y = 378, moving down at 600 px/s into floor at y = 400
      // Ball bottom is at 378 + 18 = 396 (4px above floor)
      var state = BallState(
        position: const BounceVec2(200.0, 378.0),
        velocity: const BounceVec2(0.0, 600.0),
        isGrounded: false,
      );

      state = physics.update(state, [floor], dt: 1.0 / 60.0);

      expect(state.squashX, greaterThan(1.1)); // Horizontal expansion
      expect(state.squashY, lessThan(0.95)); // Vertical compression
    });
  });

  group('Stage 5A: Advanced Mechanics & Controls Polish', () {
    final floor = RectPlatform.fromLTRB(0.0, 400.0, 500.0, 450.0);
    final ledge = RectPlatform.fromLTRB(0.0, 400.0, 100.0, 450.0);

    test('coyote time allows jumping within 100ms after leaving a ledge', () {
      // Start ball right at the edge of ledge
      var state = BallState(
        position: const BounceVec2(95.0, 382.0),
        velocity: const BounceVec2(250.0, 0.0),
        isGrounded: true,
      );

      // Roll past the edge for 3 frames (50ms < 100ms coyoteTime)
      for (int i = 0; i < 3; i++) {
        state = physics.update(state, [ledge], horizontalInput: 1.0, dt: 1.0 / 60.0);
      }
      expect(state.isGrounded, isFalse);
      expect(state.coyoteTimer, lessThan(BounceConfig.coyoteTime));

      // Trigger jump during coyote window
      state = physics.update(state, [ledge], jumpPressed: true, dt: 1.0 / 60.0);

      expect(state.velocity.y, lessThan(-400.0)); // Successfully jumped!
      expect(state.hasJumped, isTrue);
    });

    test('coyote time expires after 100ms preventing late jumps', () {
      var state = BallState(
        position: const BounceVec2(95.0, 382.0),
        velocity: const BounceVec2(250.0, 0.0),
        isGrounded: true,
      );

      // Roll off ledge and fall for 10 frames (166ms > 100ms coyoteTime)
      for (int i = 0; i < 10; i++) {
        state = physics.update(state, [ledge], horizontalInput: 1.0, dt: 1.0 / 60.0);
      }
      expect(state.isGrounded, isFalse);
      expect(state.coyoteTimer, greaterThan(BounceConfig.coyoteTime));

      // Attempt jump after coyote time expired
      state = physics.update(state, [ledge], jumpPressed: true, dt: 1.0 / 60.0);

      // Must NOT jump; velocity remains downward (positive)
      expect(state.velocity.y, greaterThan(0.0));
    });

    test('cannot double-jump during coyote window', () {
      var state = BallState(
        position: const BounceVec2(95.0, 382.0),
        velocity: const BounceVec2(250.0, 0.0),
        isGrounded: true,
      );

      // Roll off ledge
      for (int i = 0; i < 3; i++) {
        state = physics.update(state, [ledge], horizontalInput: 1.0, dt: 1.0 / 60.0);
      }
      expect(state.isGrounded, isFalse);

      // Jump 1: consumes coyote jump
      state = physics.update(state, [ledge], jumpPressed: true, dt: 1.0 / 60.0);
      expect(state.hasJumped, isTrue);

      // Jump 2 attempt in next frame
      final vyBefore = state.velocity.y;
      state = physics.update(state, [ledge], jumpPressed: true, dt: 1.0 / 60.0);

      // Velocity should continue downward trajectory (gravity added), not reset to jump impulse
      expect(state.velocity.y, greaterThan(vyBefore));
    });

    test('jump buffering executes jump upon landing if pressed within 120ms', () {
      // Ball falling down toward floor at y = 400. Ball at y = 378 (bottom at 396, 4px above floor).
      var state = BallState(
        position: const BounceVec2(200.0, 378.0),
        velocity: const BounceVec2(0.0, 300.0),
        isGrounded: false,
      );

      // Press jump while falling onto floor in the next frame
      state = physics.update(state, [floor], jumpPressed: true, dt: 1.0 / 60.0);

      // Jump triggered via buffer upon landing!
      expect(state.velocity.y, lessThan(-400.0));
    });

    test('jump buffering expires if pressed too early before landing', () {
      // Ball high in the air
      var state = BallState(
        position: const BounceVec2(200.0, 200.0),
        velocity: const BounceVec2(0.0, 100.0),
        isGrounded: false,
      );

      // Tap jump
      state = physics.update(state, [floor], jumpPressed: true, dt: 1.0 / 60.0);

      // Advance 15 frames (250ms > 120ms buffer)
      for (int i = 0; i < 15; i++) {
        state = physics.update(state, [floor], jumpPressed: false, dt: 1.0 / 60.0);
      }

      expect(state.jumpBufferTimer, 0.0); // Buffer expired
    });

    test('variable jump height: releasing jump button cuts upward velocity', () {
      final initial = BallState(
        position: const BounceVec2(200.0, 382.0),
        velocity: BounceVec2.zero,
        isGrounded: true,
      );

      // Simulation A: Full Jump (holding jump button continuously)
      var fullState = initial;
      fullState = physics.update(fullState, [floor], jumpPressed: true, dt: 1.0 / 60.0);
      double minFullY = fullState.position.y;
      for (int i = 0; i < 30; i++) {
        fullState = physics.update(fullState, [floor], jumpPressed: true, dt: 1.0 / 60.0);
        if (fullState.position.y < minFullY) minFullY = fullState.position.y;
      }

      // Simulation B: Short Hop (releasing jump button immediately on frame 2)
      var shortState = initial;
      shortState = physics.update(shortState, [floor], jumpPressed: true, dt: 1.0 / 60.0);
      double minShortY = shortState.position.y;
      for (int i = 0; i < 30; i++) {
        shortState = physics.update(shortState, [floor], jumpPressed: false, dt: 1.0 / 60.0);
        if (shortState.position.y < minShortY) minShortY = shortState.position.y;
      }

      // In 2D canvas, smaller Y = higher altitude. Short hop must peak lower (higher Y value).
      expect(minShortY, greaterThan(minFullY));
      expect(minShortY - minFullY, greaterThan(20.0)); // Noticeable jump height difference
    });

    test('springboard platform produces powerful upward bounce', () {
      final springboard = RectPlatform.springboard(100.0, 400.0, 300.0, 430.0);

      // Drop ball onto springboard: center at y = 380, bottom at 398, velocity 300 px/s
      var state = BallState(
        position: const BounceVec2(200.0, 380.0),
        velocity: const BounceVec2(0.0, 300.0),
        isGrounded: false,
      );

      bool hitSpringboardCallback = false;
      state = physics.update(
        state,
        [springboard],
        dt: 1.0 / 60.0,
        onPlatformHit: (p) {
          if (p.isSpringboard) hitSpringboardCallback = true;
        },
      );

      expect(hitSpringboardCallback, isTrue);
      expect(state.velocity.y, lessThan(-600.0));
      expect(state.squashX, greaterThan(1.2)); // Extra juicy squash
    });

    test('one-way platform allows upward passage and blocks downward fall', () {
      final oneWay = RectPlatform.fromLTRB(100.0, 300.0, 300.0, 320.0, isOneWay: true);

      // 1. Upward motion passing through from below
      final upwardRes = physics.checkCircleAABB(
        const BounceVec2(200.0, 310.0),
        18.0,
        oneWay,
        velocity: const BounceVec2(0.0, -350.0),
      );
      expect(upwardRes.hasCollision, isFalse);

      // 2. Downward motion landing on top
      final downwardRes = physics.checkCircleAABB(
        const BounceVec2(200.0, 290.0),
        18.0,
        oneWay,
        velocity: const BounceVec2(0.0, 250.0),
      );
      expect(downwardRes.hasCollision, isTrue);
      expect(downwardRes.normal.y, -1.0); // Upward normal
    });
  });
}
