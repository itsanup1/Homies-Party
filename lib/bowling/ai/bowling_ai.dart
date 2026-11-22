import 'dart:math' as math;
import '../bowling_config.dart';
import '../models/bowling_models.dart';
import '../physics/bowling_physics.dart';

/// Strategy parameters calculated by the AI for a bowling roll.
class BowlingThrowPlan {
  final double startX; // Release position across the approach line
  final double aimAngle; // Horizontal aim radians (-left, +right)
  final double rollSpeed; // cm/s
  final double spinHook; // -1.0 to +1.0

  const BowlingThrowPlan({
    required this.startX,
    required this.aimAngle,
    required this.rollSpeed,
    required this.spinHook,
  });
}

/// Fair, medium-skill Bowling AI with humanized aim and power errors.
class BowlingAI {
  final math.Random _random;

  BowlingAI({math.Random? random}) : _random = random ?? math.Random();

  BowlingThrowPlan planRoll({
    required List<BowlingPin> currentPins,
    required bool isFreshRack,
  }) {
    if (isFreshRack) {
      return _planPocketStrike();
    } else {
      return _planSpareConversion(currentPins);
    }
  }

  BowlingThrowPlan _planPocketStrike() {
    // 55% aim for the 1-3 pocket (+4.0 cm at pin deck), 45% aim for direct center
    final aimForPocket = _random.nextDouble() < 0.55;
    final targetX = aimForPocket ? (_random.nextBool() ? 3.8 : -3.8) : 0.0;

    // Slight starting offset on the approach
    final startX = (targetX > 0 ? -6.0 : (targetX < 0 ? 6.0 : 0.0)) +
        (_random.nextDouble() - 0.5) * 4.0;

    // Hook towards the target
    final hook = targetX > 0 ? -0.15 : (targetX < 0 ? 0.15 : 0.0);

    // Calculate angle towards headpin from startX
    final dy = BowlingConfig.laneLength - BowlingConfig.ballStartZ;
    final dx = targetX - startX;
    final idealAngle = math.atan2(dx, dy);

    // Inject medium-skill human error (+- 0.018 radians ~ 1.0 degree)
    final angleError = (_random.nextDouble() - 0.5) * 0.035;
    final speed = BowlingConfig.defaultRollSpeed +
        (_random.nextDouble() - 0.5) * 200.0;

    return BowlingThrowPlan(
      startX: startX.clamp(-BowlingConfig.laneHalfWidth + 12.0, BowlingConfig.laneHalfWidth - 12.0),
      aimAngle: idealAngle + angleError,
      rollSpeed: speed.clamp(BowlingConfig.minRollSpeed, BowlingConfig.maxRollSpeed),
      spinHook: hook + (_random.nextDouble() - 0.5) * 0.06,
    );
  }

  BowlingThrowPlan _planSpareConversion(List<BowlingPin> pins) {
    // Collect all standing pins
    final standing = pins.where((p) => BowlingPhysics.isPinStanding(p)).toList();

    if (standing.isEmpty) {
      return _planPocketStrike();
    }

    // Target the centroid of the remaining cluster
    double avgX = 0.0;
    double avgY = 0.0;
    for (final p in standing) {
      avgX += p.position.x;
      avgY += p.position.y;
    }
    avgX /= standing.length;
    avgY /= standing.length;

    // Direct line from approach center
    final startX = (_random.nextDouble() - 0.5) * 8.0;
    final dy = avgY - BowlingConfig.ballStartZ;
    final dx = avgX - startX;
    final idealAngle = math.atan2(dx, dy);

    // Fair error: medium-skill bot converts spares ~65% of the time
    final error = (_random.nextDouble() - 0.5) * 0.032;
    final speed = BowlingConfig.defaultRollSpeed +
        (_random.nextDouble() - 0.5) * 150.0;

    return BowlingThrowPlan(
      startX: startX,
      aimAngle: idealAngle + error,
      rollSpeed: speed,
      spinHook: (_random.nextDouble() - 0.5) * 0.04,
    );
  }
}
