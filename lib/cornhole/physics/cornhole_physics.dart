import 'dart:math' as math;
import '../cornhole_config.dart';
import '../models/cornhole_models.dart';

/// Collision event callback data for audio/haptic feedback and UI banners.
enum CornholePhysicsEvent {
  boardImpact,
  holeSink,
  airmailSink,
  grassLanding,
  bagCollision,
  bagKnockedOff,
}

/// Physics engine for Cornhole ballistics, inclined board collisions,
/// surface sliding friction, hole sink, and bag-to-bag interactions.
class CornholePhysics {
  /// Steps physics forward with sub-steps for ultra-smooth simulation without tunneling.
  static List<CornholePhysicsEvent> stepWithSubSteps({
    required List<CornholeBag> bags,
    required double dt,
    double windSpeedX = 0.0,
    int subSteps = 2,
  }) {
    final allEvents = <CornholePhysicsEvent>[];
    final subDt = dt / subSteps;
    for (int i = 0; i < subSteps; i++) {
      final evs = step(bags: bags, dt: subDt, windSpeedX: windSpeedX);
      allEvents.addAll(evs);
    }
    return allEvents;
  }

  /// Steps all active and resting bags forward by [dt] seconds.
  /// Returns any gameplay events triggered during this step.
  static List<CornholePhysicsEvent> step({
    required List<CornholeBag> bags,
    required double dt,
    double windSpeedX = 0.0,
  }) {
    final events = <CornholePhysicsEvent>[];
    final theta = CornholeConfig.boardInclineAngle;
    final sinTheta = math.sin(theta);
    final cosTheta = math.cos(theta);

    for (final bag in bags) {
      if (bag.status == BagStatus.inHand) continue;

      // --- Falling into hole animation ---
      if (bag.status == BagStatus.inHole) {
        if (bag.position.z > -25.0) {
          bag.position = bag.position.copyWith(
            z: bag.position.z + bag.velocity.z * dt,
          );
        } else {
          bag.velocity = Vector3.zero;
        }
        continue;
      }

      // --- Flying state ---
      if (bag.status == BagStatus.flying) {
        // Gravity & Wind
        final vzNew = bag.velocity.z - CornholeConfig.gravity * dt;
        final vxNew = bag.velocity.x +
            (windSpeedX - bag.velocity.x) * CornholeConfig.airDrag * 50.0 * dt;
        final vyNew = bag.velocity.y;

        bag.velocity = Vector3(vxNew, vyNew, vzNew);
        bag.position = bag.position + bag.velocity * dt;
        bag.rotation += bag.angularVelocity * dt;

        // Check if over board area
        final inBoardX = bag.position.x.abs() <= CornholeConfig.boardWidth / 2;
        final inBoardY = bag.position.y >= 0 &&
            bag.position.y <= CornholeConfig.boardLength;

        if (inBoardX && inBoardY) {
          final boardZ = _boardZAt(bag.position.y);

          // Hole check
          final distToHole = math.sqrt(
            math.pow(bag.position.x - CornholeConfig.holeCenterX, 2) +
                math.pow(bag.position.y - CornholeConfig.holeCenterY, 2),
          );

          if (distToHole <= CornholeConfig.holeRadius &&
              bag.position.z <= boardZ + 4.0) {
            // Sunk in hole!
            if (bag.isAirmail) {
              events.add(CornholePhysicsEvent.airmailSink);
            } else {
              events.add(CornholePhysicsEvent.holeSink);
            }
            bag.status = BagStatus.inHole;
            bag.velocity = const Vector3(0, 0, -140.0);
            continue;
          }

          // Board contact
          if (bag.position.z <= boardZ) {
            bag.position = bag.position.copyWith(z: boardZ);
            events.add(CornholePhysicsEvent.boardImpact);

            // Decompose velocity relative to inclined plane
            final vl = bag.velocity.x;
            final vt = bag.velocity.y * cosTheta + bag.velocity.z * sinTheta;
            final vn = -bag.velocity.y * sinTheta + bag.velocity.z * cosTheta;

            if (vn < -16.0) {
              // Bounce
              final vnBounced = -vn * CornholeConfig.boardRestitution;
              final vlFric = vl * (1.0 - CornholeConfig.boardKineticFriction * 0.35);
              final vtFric = vt * (1.0 - CornholeConfig.boardKineticFriction * 0.35);

              bag.velocity = Vector3(
                vlFric,
                vtFric * cosTheta - vnBounced * sinTheta,
                vtFric * sinTheta + vnBounced * cosTheta,
              );
              bag.position = bag.position.copyWith(z: boardZ + 0.5);
            } else {
              // Settle into slide
              bag.status = BagStatus.sliding;
              bag.isAirmail = false; // touched board, sliding now
              bag.velocity = Vector3(vl, vt * cosTheta, vt * sinTheta);
            }
          }
        } else {
          // Outside board -> hits grass
          if (bag.position.z <= 0.0) {
            bag.position = bag.position.copyWith(z: 0.0);
            events.add(CornholePhysicsEvent.grassLanding);

            if (bag.velocity.z.abs() > 15.0) {
              bag.velocity = bag.velocity.copyWith(
                z: -bag.velocity.z * CornholeConfig.groundRestitution,
              );
            } else {
              bag.velocity = bag.velocity.copyWith(z: 0.0);
            }
            bag.velocity = bag.velocity * (1.0 - CornholeConfig.groundFriction * dt * 8.0);

            if (bag.velocity.length < CornholeConfig.velocityRestThreshold) {
              bag.velocity = Vector3.zero;
              bag.status = BagStatus.offBoard;
            }
          }
        }
      }

      // --- Sliding state ---
      else if (bag.status == BagStatus.sliding) {
        final inBoardX = bag.position.x.abs() <= CornholeConfig.boardWidth / 2;
        final inBoardY = bag.position.y >= 0 &&
            bag.position.y <= CornholeConfig.boardLength;

        if (!inBoardX || !inBoardY) {
          // Slid off the edge of the board!
          bag.status = BagStatus.offBoard;
          bag.position = bag.position.copyWith(z: 0.0);
          bag.velocity = Vector3.zero;
          events.add(CornholePhysicsEvent.bagKnockedOff);
          continue;
        }

        // Check if slid into hole
        final distToHole = math.sqrt(
          math.pow(bag.position.x - CornholeConfig.holeCenterX, 2) +
              math.pow(bag.position.y - CornholeConfig.holeCenterY, 2),
        );
        if (distToHole <= CornholeConfig.holeRadius) {
          bag.status = BagStatus.inHole;
          bag.velocity = const Vector3(0, 0, -140.0);
          events.add(CornholePhysicsEvent.holeSink);
          continue;
        }

        // Sliding on inclined plane
        final boardZ = _boardZAt(bag.position.y);
        bag.position = bag.position.copyWith(z: boardZ);

        // Decompose to surface tangent coordinates
        final vl = bag.velocity.x;
        final vt = bag.velocity.y * cosTheta + bag.velocity.z * sinTheta;
        final speed = math.sqrt(vl * vl + vt * vt);

        // Normal force and kinetic friction
        final fn = CornholeConfig.gravity * cosTheta;
        final fFric = CornholeConfig.boardKineticFriction * fn;
        final aGravityTangent = -CornholeConfig.gravity * sinTheta; // Down incline

        if (speed > 0.1) {
          final aFricL = -fFric * (vl / speed);
          final aFricT = -fFric * (vt / speed) + aGravityTangent;

          var vlNew = vl + aFricL * dt;
          var vtNew = vt + aFricT * dt;

          final newSpeed = math.sqrt(vlNew * vlNew + vtNew * vtNew);
          if (newSpeed < CornholeConfig.velocityRestThreshold &&
              aGravityTangent.abs() <= CornholeConfig.boardStaticFriction * fn) {
            // Rest on board
            bag.velocity = Vector3.zero;
            bag.status = BagStatus.onBoard;
          } else {
            bag.velocity = Vector3(
              vlNew,
              vtNew * cosTheta,
              vtNew * sinTheta,
            );
            bag.position = bag.position + bag.velocity * dt;
            bag.position = bag.position.copyWith(z: _boardZAt(bag.position.y));
          }
        } else {
          bag.velocity = Vector3.zero;
          bag.status = BagStatus.onBoard;
        }
      }
    }

    // --- Bag-to-bag collision resolution (Impact force dependent) ---
    for (int i = 0; i < bags.length; i++) {
      for (int j = i + 1; j < bags.length; j++) {
        final a = bags[i];
        final b = bags[j];

        if (a.status == BagStatus.inHand || b.status == BagStatus.inHand) continue;
        if (a.status == BagStatus.inHole || b.status == BagStatus.inHole) continue;

        final dx = a.position.x - b.position.x;
        final dy = a.position.y - b.position.y;
        final dist = math.sqrt(dx * dx + dy * dy);
        final minDist = CornholeConfig.bagRadius * 2.0;

        if (dist < minDist && dist > 0.001) {
          final nx = dx / dist;
          final ny = dy / dist;

          // Relative velocity in XY
          final rvx = a.velocity.x - b.velocity.x;
          final rvy = a.velocity.y - b.velocity.y;
          final velAlongNormal = rvx * nx + rvy * ny;

          if (velAlongNormal < 0) {
            final impactSpeed = velAlongNormal.abs();

            // Calibrate impulse scale based on impact force
            double impulseMultiplier;
            if (impactSpeed < 10.0) {
              // Light touch: barely moves the other bag
              impulseMultiplier = 0.35;
            } else if (impactSpeed >= 25.0) {
              // Hard hit: pushes it far, can knock bags off
              impulseMultiplier = 1.15;
            } else {
              impulseMultiplier = 0.75;
            }

            final impulse = -(1.0 + CornholeConfig.bagCollisionRestitution) *
                velAlongNormal *
                impulseMultiplier /
                2.0;

            final impulseX = impulse * nx;
            final impulseY = impulse * ny;

            a.velocity = Vector3(
              a.velocity.x + impulseX,
              a.velocity.y + impulseY,
              a.velocity.z,
            );
            b.velocity = Vector3(
              b.velocity.x - impulseX,
              b.velocity.y - impulseY,
              b.velocity.z,
            );

            // Wake resting bags to sliding if impulse is sufficient
            if (impulse.abs() > 4.0) {
              if (a.status == BagStatus.onBoard) a.status = BagStatus.sliding;
              if (b.status == BagStatus.onBoard) b.status = BagStatus.sliding;
            }

            events.add(CornholePhysicsEvent.bagCollision);

            // Positional nudge to prevent overlap sticking
            final overlap = minDist - dist;
            a.position = a.position.copyWith(
              x: a.position.x + nx * overlap * 0.5,
              y: a.position.y + ny * overlap * 0.5,
            );
            b.position = b.position.copyWith(
              x: b.position.x - nx * overlap * 0.5,
              y: b.position.y - ny * overlap * 0.5,
            );
          }
        }
      }
    }

    return events;
  }

  /// Calculates the Z elevation of the board surface at a given Y coordinate.
  static double _boardZAt(double y) {
    final clampedY = y.clamp(0.0, CornholeConfig.boardLength);
    final t = clampedY / CornholeConfig.boardLength;
    return CornholeConfig.boardFrontHeight +
        t * (CornholeConfig.boardBackHeight - CornholeConfig.boardFrontHeight);
  }

  /// Checks if all bags on the field have finished moving.
  static bool areAllBagsSettled(List<CornholeBag> bags) {
    for (final bag in bags) {
      if (bag.status == BagStatus.flying || bag.status == BagStatus.sliding) {
        return false;
      }
      if (bag.status == BagStatus.inHole && bag.position.z > -20.0) {
        return false;
      }
    }
    return true;
  }
}
