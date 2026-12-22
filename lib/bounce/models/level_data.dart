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

/// Visual kind of collectible item.
enum CollectibleType { star, coin }

/// A collectible Star or Gold Coin offering score and level mastery.
class BounceCollectible {
  final String id;
  final BounceVec2 position;
  final double radius;
  final bool isCollected;
  final CollectibleType type;

  const BounceCollectible({
    required this.id,
    required this.position,
    this.radius = 14.0,
    this.isCollected = false,
    this.type = CollectibleType.star,
  });

  BounceCollectible copyWith({bool? isCollected}) {
    return BounceCollectible(
      id: id,
      position: position,
      radius: radius,
      isCollected: isCollected ?? this.isCollected,
      type: type,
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

/// A solid platform that patrols back and forth between [start] and [end].
class MovingPlatform {
  final String id;
  final BounceVec2 start;
  final BounceVec2 end;
  final double width;
  final double height;
  final double speed;
  final double phaseOffset;

  const MovingPlatform({
    required this.id,
    required this.start,
    required this.end,
    required this.width,
    this.height = 24.0,
    this.speed = 70.0,
    this.phaseOffset = 0.0,
  });

  RectPlatform rectAt(double timeSeconds) {
    final dist = start.distanceTo(end);
    if (dist <= 0.0 || speed <= 0.0) {
      return RectPlatform(left: start.x, top: start.y, width: width, height: height);
    }
    final t = ((timeSeconds + phaseOffset) * speed / dist) % 2.0;
    final p = t <= 1.0 ? t : 2.0 - t;
    final eased = (1.0 - math.cos(p * math.pi)) * 0.5;
    final x = start.x + (end.x - start.x) * eased;
    final y = start.y + (end.y - start.y) * eased;
    return RectPlatform(left: x, top: y, width: width, height: height);
  }
}

/// Hanging spiked piston/crusher that slams down and retracts periodically.
class CrusherTrap {
  final String id;
  final double x;
  final double topY;
  final double bottomY;
  final double width;
  final double headHeight;
  final double cycleSeconds;
  final double phaseOffset;

  const CrusherTrap({
    required this.id,
    required this.x,
    required this.topY,
    required this.bottomY,
    this.width = 76.0,
    this.headHeight = 36.0,
    this.cycleSeconds = 2.6,
    this.phaseOffset = 0.0,
  });

  double headTopAt(double timeSeconds) {
    final u = ((timeSeconds + phaseOffset) % cycleSeconds) / cycleSeconds;
    final double p;
    if (u < 0.25) {
      p = (u / 0.25) * (u / 0.25);
    } else if (u < 0.48) {
      p = 1.0;
    } else {
      p = 1.0 - ((u - 0.48) / 0.52);
    }
    return topY + (bottomY - topY) * p.clamp(0.0, 1.0);
  }

  RectPlatform spikeBoxAt(double timeSeconds) {
    final ty = headTopAt(timeSeconds);
    return RectPlatform(
      left: x + 4.0,
      top: ty + headHeight - 4.0,
      width: width - 8.0,
      height: 14.0,
    );
  }
}

/// Stone platform that cracks on contact, falls away, and respawns.
class CollapsingPlatform {
  final String id;
  final double left;
  final double top;
  final double width;
  final double height;
  final bool triggered;
  final double timer;
  final double fallOffset;

  const CollapsingPlatform({
    required this.id,
    required this.left,
    required this.top,
    required this.width,
    this.height = 24.0,
    this.triggered = false,
    this.timer = 0.0,
    this.fallOffset = 0.0,
  });

  bool get isSolid => !triggered || timer < 0.45;

  RectPlatform get rect => RectPlatform(
        left: left,
        top: top + fallOffset,
        width: width,
        height: height,
      );

  CollapsingPlatform copyWith({
    bool? triggered,
    double? timer,
    double? fallOffset,
  }) {
    return CollapsingPlatform(
      id: id,
      left: left,
      top: top,
      width: width,
      height: height,
      triggered: triggered ?? this.triggered,
      timer: timer ?? this.timer,
      fallOffset: fallOffset ?? this.fallOffset,
    );
  }
}

/// Physics-based wooden seesaw plank that tilts according to ball weight.
class SeesawPlatform {
  final String id;
  final BounceVec2 pivot;
  final double halfLength;
  final double thickness;
  final double angle;
  final double angularVelocity;

  const SeesawPlatform({
    required this.id,
    required this.pivot,
    this.halfLength = 72.0,
    this.thickness = 16.0,
    this.angle = 0.0,
    this.angularVelocity = 0.0,
  });

  double surfaceYAt(double worldX) {
    final dx = worldX - pivot.x;
    return pivot.y + math.tan(angle) * dx - thickness * 0.5;
  }

  SeesawPlatform copyWith({double? angle, double? angularVelocity}) {
    return SeesawPlatform(
      id: id,
      pivot: pivot,
      halfLength: halfLength,
      thickness: thickness,
      angle: angle ?? this.angle,
      angularVelocity: angularVelocity ?? this.angularVelocity,
    );
  }
}

/// Rope-supported wooden plank swinging naturally like a pendulum.
class SwingingPlatform {
  final String id;
  final BounceVec2 anchor;
  final double ropeLength;
  final double width;
  final double height;
  final double maxAngle;
  final double periodSeconds;
  final double phaseOffset;

  const SwingingPlatform({
    required this.id,
    required this.anchor,
    this.ropeLength = 110.0,
    this.width = 96.0,
    this.height = 16.0,
    this.maxAngle = 0.42,
    this.periodSeconds = 3.2,
    this.phaseOffset = 0.0,
  });

  double angleAt(double timeSeconds) {
    final w = (2.0 * math.pi) / periodSeconds;
    return maxAngle * math.sin(w * timeSeconds + phaseOffset);
  }

  BounceVec2 centerAt(double timeSeconds) {
    final a = angleAt(timeSeconds);
    return BounceVec2(
      anchor.x + math.sin(a) * ropeLength,
      anchor.y + math.cos(a) * ropeLength,
    );
  }

  RectPlatform rectAt(double timeSeconds) {
    final c = centerAt(timeSeconds);
    return RectPlatform(
      left: c.x - width * 0.5,
      top: c.y - height * 0.5,
      width: width,
      height: height,
    );
  }
}

/// Rotating 4-arm wooden cross obstacle.
class RotatingSpinner {
  final String id;
  final BounceVec2 center;
  final double armLength;
  final double armThickness;
  final double angularSpeed;

  const RotatingSpinner({
    required this.id,
    required this.center,
    this.armLength = 58.0,
    this.armThickness = 14.0,
    this.angularSpeed = 1.6,
  });

  double angleAt(double timeSeconds) => timeSeconds * angularSpeed;
}

/// Pushable wooden crate that slides on platforms when nudged by the ball.
class PushableCrate {
  final String id;
  final BounceVec2 position;
  final double size;
  final double vx;
  final double vy;

  const PushableCrate({
    required this.id,
    required this.position,
    this.size = 38.0,
    this.vx = 0.0,
    this.vy = 0.0,
  });

  RectPlatform get rect => RectPlatform(
        left: position.x,
        top: position.y,
        width: size,
        height: size,
      );

  PushableCrate copyWith({BounceVec2? position, double? vx, double? vy}) {
    return PushableCrate(
      id: id,
      position: position ?? this.position,
      size: size,
      vx: vx ?? this.vx,
      vy: vy ?? this.vy,
    );
  }
}

/// Stone block that falls when the ball approaches underneath, then resets.
class FallingBlock {
  final String id;
  final double left;
  final double startTop;
  final double width;
  final double height;
  final double maxFallDistance;
  final bool triggered;
  final double currentTop;
  final double vy;
  final double resetTimer;

  const FallingBlock({
    required this.id,
    required this.left,
    required this.startTop,
    this.width = 44.0,
    this.height = 44.0,
    this.maxFallDistance = 170.0,
    this.triggered = false,
    double? currentTop,
    this.vy = 0.0,
    this.resetTimer = 0.0,
  }) : currentTop = currentTop ?? startTop;

  RectPlatform get rect => RectPlatform(
        left: left,
        top: currentTop,
        width: width,
        height: height,
      );

  FallingBlock copyWith({
    bool? triggered,
    double? currentTop,
    double? vy,
    double? resetTimer,
  }) {
    return FallingBlock(
      id: id,
      left: left,
      startTop: startTop,
      width: width,
      height: height,
      maxFallDistance: maxFallDistance,
      triggered: triggered ?? this.triggered,
      currentTop: currentTop ?? this.currentTop,
      vy: vy ?? this.vy,
      resetTimer: resetTimer ?? this.resetTimer,
    );
  }
}

enum BounceEnemyKind { angryCrate, bee, tiki }

/// Moving cartoon enemy hazard (angry crate, flying bee, or ancient tiki).
class BounceEnemy {
  final String id;
  final BounceEnemyKind kind;
  final BounceVec2 start;
  final BounceVec2 end;
  final double size;
  final double speed;

  const BounceEnemy({
    required this.id,
    required this.kind,
    required this.start,
    required this.end,
    this.size = 38.0,
    this.speed = 65.0,
  });

  BounceVec2 centerAt(double timeSeconds) {
    final dist = start.distanceTo(end);
    if (dist <= 0.0 || speed <= 0.0) return start;
    final t = (timeSeconds * speed / dist) % 2.0;
    final p = t <= 1.0 ? t : 2.0 - t;
    final bob = kind == BounceEnemyKind.bee ? math.sin(timeSeconds * 6.0) * 8.0 : 0.0;
    return BounceVec2(
      start.x + (end.x - start.x) * p,
      start.y + (end.y - start.y) * p + bob,
    );
  }

  bool checkCollision(BounceVec2 ballCenter, double ballRadius, double timeSeconds) {
    final c = centerAt(timeSeconds);
    final half = size * 0.44;
    final cx = ballCenter.x.clamp(c.x - half, c.x + half);
    final cy = ballCenter.y.clamp(c.y - half, c.y + half);
    final diff = ballCenter - BounceVec2(cx, cy);
    final eff = ballRadius * 0.85;
    return diff.lengthSquared <= eff * eff;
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
  final List<MovingPlatform> movingPlatforms;
  final List<CrusherTrap> crushers;
  final List<CollapsingPlatform> collapsingPlatforms;
  final List<SeesawPlatform> seesaws;
  final List<SwingingPlatform> swingingPlatforms;
  final List<RotatingSpinner> spinners;
  final List<PushableCrate> crates;
  final List<FallingBlock> fallingBlocks;
  final List<BounceEnemy> enemies;
  final bool hasWaterfalls;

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
    this.movingPlatforms = const [],
    this.crushers = const [],
    this.collapsingPlatforms = const [],
    this.seesaws = const [],
    this.swingingPlatforms = const [],
    this.spinners = const [],
    this.crates = const [],
    this.fallingBlocks = const [],
    this.enemies = const [],
    this.hasWaterfalls = false,
  });

  BounceLevelData copyWith({
    List<BounceHazard>? hazards,
    List<BounceCollectible>? collectibles,
    List<BounceCheckpoint>? checkpoints,
    BounceThemeType? themeType,
    List<CollapsingPlatform>? collapsingPlatforms,
    List<SeesawPlatform>? seesaws,
    List<PushableCrate>? crates,
    List<FallingBlock>? fallingBlocks,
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
      movingPlatforms: movingPlatforms,
      crushers: crushers,
      collapsingPlatforms: collapsingPlatforms ?? this.collapsingPlatforms,
      seesaws: seesaws ?? this.seesaws,
      swingingPlatforms: swingingPlatforms,
      spinners: spinners,
      crates: crates ?? this.crates,
      fallingBlocks: fallingBlocks ?? this.fallingBlocks,
      enemies: enemies,
      hasWaterfalls: hasWaterfalls,
    );
  }
}

