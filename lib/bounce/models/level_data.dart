import 'dart:math' as math;

import '../bounce_vec2.dart';
import 'bounce_models.dart';
import 'bounce_theme.dart';

/// Categories of lethal environmental hazards.
enum HazardType {
  /// Static surface spikes.
  spikes,

  /// Bottomless pit / abyss fall.
  pit,

  /// Patrolling kinematic spike beetle or pendulum hazard.
  movingSpike,
}

/// A hazard entity capable of damaging or eliminating the player ball on contact.
/// Pure Dart model with zero Flutter framework dependencies.
class BounceHazard {
  final String id;
  final HazardType type;
  final RectPlatform bounds;
  final BounceVec2? patrolStart;
  final BounceVec2? patrolEnd;
  final double patrolSpeed;

  const BounceHazard({
    required this.id,
    required this.type,
    required this.bounds,
    this.patrolStart,
    this.patrolEnd,
    this.patrolSpeed = 80.0,
  });

  /// Factory for static floor or ceiling spikes.
  factory BounceHazard.spikes({
    required String id,
    required double left,
    required double top,
    required double width,
    required double height,
  }) {
    return BounceHazard(
      id: id,
      type: HazardType.spikes,
      bounds: RectPlatform(
        left: left,
        top: top,
        width: width,
        height: height,
      ),
    );
  }

  /// Factory for a moving hazard patrolling back and forth between two waypoints.
  factory BounceHazard.moving({
    required String id,
    required BounceVec2 start,
    required BounceVec2 end,
    double width = 32.0,
    double height = 32.0,
    double speed = 80.0,
  }) {
    return BounceHazard(
      id: id,
      type: HazardType.movingSpike,
      bounds: RectPlatform(
        left: start.x - width / 2.0,
        top: start.y - height / 2.0,
        width: width,
        height: height,
      ),
      patrolStart: start,
      patrolEnd: end,
      patrolSpeed: speed,
    );
  }

  /// Calculates the current world center position of the hazard at time [timeSeconds].
  BounceVec2 getCurrentCenter(double timeSeconds) {
    if (type != HazardType.movingSpike || patrolStart == null || patrolEnd == null) {
      return bounds.center;
    }

    final distance = patrolStart!.distanceTo(patrolEnd!);
    if (distance == 0.0) return patrolStart!;

    final totalCycleDuration = (distance * 2.0) / patrolSpeed;
    if (totalCycleDuration <= 0.0) return patrolStart!;

    final modTime = timeSeconds % totalCycleDuration;
    final halfCycle = distance / patrolSpeed;

    double progress;
    if (modTime <= halfCycle) {
      progress = modTime / halfCycle;
    } else {
      progress = 1.0 - ((modTime - halfCycle) / halfCycle);
    }

    // Smooth sinusoidal easing
    final eased = (1.0 - math.cos(progress * math.pi)) / 2.0;
    return BounceVec2(
      patrolStart!.x + (patrolEnd!.x - patrolStart!.x) * eased,
      patrolStart!.y + (patrolEnd!.y - patrolStart!.y) * eased,
    );
  }

  /// Gets the dynamic bounding box at time [timeSeconds].
  RectPlatform getCurrentBounds(double timeSeconds) {
    if (type != HazardType.movingSpike || patrolStart == null || patrolEnd == null) {
      return bounds;
    }
    final center = getCurrentCenter(timeSeconds);
    return RectPlatform(
      left: center.x - bounds.width / 2.0,
      top: center.y - bounds.height / 2.0,
      width: bounds.width,
      height: bounds.height,
    );
  }

  /// Checks if the ball with center [ballCenter] and radius [ballRadius] collides with this hazard.
  bool checkCollision(BounceVec2 ballCenter, double ballRadius, double timeSeconds) {
    final currentBox = getCurrentBounds(timeSeconds);
    final closestX = ballCenter.x.clamp(currentBox.left, currentBox.right);
    final closestY = ballCenter.y.clamp(currentBox.top, currentBox.bottom);
    final diff = ballCenter - BounceVec2(closestX, closestY);
    // Slightly generous collision check (uses 85% of ball radius) for fair gameplay feel
    final effectiveRadius = ballRadius * 0.85;
    return diff.lengthSquared <= (effectiveRadius * effectiveRadius);
  }
}

/// A collectible Bounce Fruit or Star offering score and level mastery.
class BounceCollectible {
  final String id;
  final BounceVec2 position;
  final double radius;
  final bool isCollected;

  const BounceCollectible({
    required this.id,
    required this.position,
    this.radius = 14.0,
    this.isCollected = false,
  });

  BounceCollectible copyWith({bool? isCollected}) {
    return BounceCollectible(
      id: id,
      position: position,
      radius: radius,
      isCollected: isCollected ?? this.isCollected,
    );
  }

  /// Checks if the ball overlaps this collectible.
  bool checkCollected(BounceVec2 ballCenter, double ballRadius) {
    if (isCollected) return false;
    final totalRadius = radius + ballRadius;
    return position.distanceSquaredTo(ballCenter) <= (totalRadius * totalRadius);
  }
}

/// A checkpoint beacon that saves the player's progress and acts as a respawn origin.
class BounceCheckpoint {
  final String id;
  final BounceVec2 position;
  final RectPlatform triggerZone;
  final bool isActivated;

  const BounceCheckpoint({
    required this.id,
    required this.position,
    required this.triggerZone,
    this.isActivated = false,
  });

  BounceCheckpoint copyWith({bool? isActivated}) {
    return BounceCheckpoint(
      id: id,
      position: position,
      triggerZone: triggerZone,
      isActivated: isActivated ?? this.isActivated,
    );
  }

  /// Checks if the ball has triggered this checkpoint.
  bool checkTriggered(BounceVec2 ballCenter, double ballRadius) {
    final closestX = ballCenter.x.clamp(triggerZone.left, triggerZone.right);
    final closestY = ballCenter.y.clamp(triggerZone.top, triggerZone.bottom);
    final diff = ballCenter - BounceVec2(closestX, closestY);
    return diff.lengthSquared <= (ballRadius * ballRadius);
  }
}

/// The goal exit ring at the end of each level.
class BounceExitPortal {
  final BounceVec2 position;
  final double radius;

  const BounceExitPortal({
    required this.position,
    this.radius = 26.0,
  });

  /// Checks if the ball has entered the portal.
  bool checkReached(BounceVec2 ballCenter, double ballRadius) {
    final reachDist = radius + ballRadius;
    return position.distanceSquaredTo(ballCenter) <= (reachDist * reachDist);
  }
}

/// Complete declarative specification of a single platformer level.
/// Pure Dart model with zero Flutter framework dependencies.
class BounceLevelData {
  final int levelNumber;
  final String name;
  final String description;
  final BounceThemeType themeType;
  final double width;
  final double height;
  final BounceVec2 spawnPoint;
  final BounceExitPortal exitPortal;
  final List<RectPlatform> platforms;
  final List<BounceHazard> hazards;
  final List<BounceCollectible> collectibles;
  final List<BounceCheckpoint> checkpoints;

  const BounceLevelData({
    required this.levelNumber,
    required this.name,
    required this.description,
    this.themeType = BounceThemeType.meadow,
    required this.width,
    required this.height,
    required this.spawnPoint,
    required this.exitPortal,
    required this.platforms,
    this.hazards = const [],
    this.collectibles = const [],
    this.checkpoints = const [],
  });

  BounceLevelData copyWith({
    List<BounceHazard>? hazards,
    List<BounceCollectible>? collectibles,
    List<BounceCheckpoint>? checkpoints,
    BounceThemeType? themeType,
  }) {
    return BounceLevelData(
      levelNumber: levelNumber,
      name: name,
      description: description,
      themeType: themeType ?? this.themeType,
      width: width,
      height: height,
      spawnPoint: spawnPoint,
      exitPortal: exitPortal,
      platforms: platforms,
      hazards: hazards ?? this.hazards,
      collectibles: collectibles ?? this.collectibles,
      checkpoints: checkpoints ?? this.checkpoints,
    );
  }
}

