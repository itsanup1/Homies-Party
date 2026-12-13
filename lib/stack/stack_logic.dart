import 'dart:math' as math;

/// A single placed shipping container in the Crane Tower Rush stack.
class StackBlock {
  StackBlock(this.left, this.width, this.colorIndex);

  final double left;
  final double width;
  final int colorIndex;

  double get right => left + width;
}

/// An overhanging offcut or missed container falling with gravity and spin.
class FallingSlice {
  FallingSlice(
    this.left,
    this.width,
    this.level,
    this.colorIndex, {
    this.vx = 0.0,
    this.vy = 0.0,
    this.angle = 0.0,
    this.angularVelocity = 0.0,
  });

  double left;
  final double width;
  final int level;
  final int colorIndex;
  double dy = 0;
  double vx;
  double vy;
  double angle;
  double angularVelocity;
}

/// An individual apartment section breaking away and tumbling during tower collapse.
class CollapsedSection {
  CollapsedSection({
    required this.left,
    required this.width,
    required this.level,
    required this.colorIndex,
    required this.delay,
    required this.vx,
    required this.vy,
    required this.angularVelocity,
  });

  double left;
  final double width;
  final int level;
  final int colorIndex;
  double delay;
  double dy = 0.0; // downward displacement in floor units
  double vx;
  double vy;
  double angle = 0.0;
  double angularVelocity;
  bool settled = false;
}

/// Dust/spark particle emitted when a shipping container lands on the tower.
class LandingParticle {
  LandingParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.isGold,
  });

  double x;
  double y;
  double vx;
  double vy;
  double size;
  double life = 1.0;
  final bool isGold;
}

enum StackDropOutcome { placed, perfect, missed }

/// Pure-Dart game engine for Crane Tower Rush (id: 'stack').
///
/// Coordinates use normalised board width `[0.0, 1.0]`.
class StackGame {
  static const double initialWidth = 0.50;
  static const double perfectTolerance = 0.02;
  static const double _baseSpeed = 0.16;
  static const double _maxSpeed = 0.52;
  static const double _speedStep = 0.010;

  final math.Random _rng = math.Random();
  final List<StackBlock> tower = [];
  final List<FallingSlice> falling = [];
  final List<CollapsedSection> collapsedSections = [];
  final List<LandingParticle> particles = [];
  double collapseTimer = 0.0;

  double activeLeft = 0.0;
  double activeWidth = initialWidth;
  double speed = _baseSpeed;
  int _direction = 1;
  int _nextColorIndex = 1;

  int score = 0;
  int bestScore;
  int perfectStreak = 0;
  int comboBonus = 0;
  int lastDropBonus = 0;
  bool isOver = false;
  bool isPaused = false;
  StackDropOutcome? lastOutcome;

  // Visual drop-from-crane animation state (1.0 = settled on tower).
  double dropAnimProgress = 1.0;
  double dropFromLeft = 0.0;
  double dropFromWidth = initialWidth;

  // Tower wobble state triggered by imperfect placements.
  double wobbleAmplitude = 0.0;
  double wobblePhase = 0.0;

  StackGame({this.bestScore = 0}) {
    _resetBoard();
  }

  /// Number of containers stacked above the foundation slab.
  int get containersPlaced => math.max(0, tower.length - 1);

  /// Normalised X position of the overhead crane trolley (`0.0`..`1.0`).
  double get craneTrolleyX => (activeLeft + activeWidth / 2).clamp(0.05, 0.95);

  /// Current horizontal wobble offset in normalised board units.
  double get currentWobble => wobbleAmplitude * math.sin(wobblePhase);

  void pause() {
    if (!isOver) isPaused = true;
  }

  void resume() {
    isPaused = false;
  }

  void togglePause() {
    if (isOver) return;
    isPaused = !isPaused;
  }

  void _resetBoard() {
    tower
      ..clear()
      ..add(StackBlock((1.0 - initialWidth) / 2, initialWidth, 0));
    falling.clear();
    collapsedSections.clear();
    particles.clear();
    collapseTimer = 0.0;
    activeWidth = initialWidth;
    activeLeft = 0.0;
    speed = _baseSpeed;
    _direction = 1;
    _nextColorIndex = 1;
    score = 0;
    perfectStreak = 0;
    comboBonus = 0;
    lastDropBonus = 0;
    isOver = false;
    isPaused = false;
    lastOutcome = null;
    dropAnimProgress = 1.0;
    dropFromLeft = 0.0;
    dropFromWidth = initialWidth;
    wobbleAmplitude = 0.0;
    wobblePhase = 0.0;
  }

  void restart() => _resetBoard();

  void step(double dtSeconds) {
    if (dtSeconds <= 0 || isPaused) return;
    final dt = dtSeconds.clamp(0.0, 0.05);

    // Advance container drop animation from crane hook down to tower.
    if (dropAnimProgress < 1.0) {
      dropAnimProgress = (dropAnimProgress + dt / 0.14).clamp(0.0, 1.0);
    }

    // Decay tower wobble oscillation.
    if (wobbleAmplitude > 0.0002) {
      wobblePhase += dt * 19.0;
      wobbleAmplitude *= math.exp(-dt * 4.2);
      if (wobbleAmplitude <= 0.0002) {
        wobbleAmplitude = 0.0;
      }
    }

    // Update falling offcuts / missed containers with gravity and rotation.
    for (var i = falling.length - 1; i >= 0; i--) {
      final f = falling[i];
      f.vy += 3.8 * dt;
      f.dy += f.vy * dt;
      f.left += f.vx * dt;
      f.angle += f.angularVelocity * dt;
      if (f.dy > 4.2) {
        falling.removeAt(i);
      }
    }

    // Update progressive chain-reaction building collapse sections.
    if (isOver && collapsedSections.isNotEmpty) {
      collapseTimer += dt;
      for (final cs in collapsedSections) {
        if (cs.settled) continue;
        if (cs.delay > 0) {
          cs.delay -= dt;
          // Initial lean/tilt before breaking free
          cs.angle += cs.angularVelocity * 0.16 * dt;
          continue;
        }
        cs.vy += 4.6 * dt;
        cs.dy += cs.vy * dt;
        cs.left += cs.vx * dt;
        cs.angle += cs.angularVelocity * dt;

        // Ground collision & bounce at level 0 (dy >= cs.level)
        final maxDrop = cs.level.toDouble();
        if (cs.dy >= maxDrop) {
          cs.dy = maxDrop;
          if (cs.vy.abs() > 0.6) {
            cs.vy = -cs.vy * 0.25;
            cs.vx *= 0.45;
            cs.angularVelocity *= 0.35;
          } else {
            cs.vy = 0.0;
            cs.vx = 0.0;
            cs.angularVelocity = 0.0;
            cs.settled = true;
          }
        }
      }
    }

    // Update landing dust & spark particles.
    for (var i = particles.length - 1; i >= 0; i--) {
      final p = particles[i];
      p.vy += 2.6 * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt * 2.1;
      if (p.life <= 0) {
        particles.removeAt(i);
      }
    }

    if (isOver) return;

    activeLeft += _direction * speed * dt;
    if (activeLeft <= 0.0) {
      activeLeft = 0.0;
      _direction = 1;
    } else if (activeLeft + activeWidth >= 1.0) {
      activeLeft = 1.0 - activeWidth;
      _direction = -1;
    }
  }

  void _spawnParticles(double left, double width, int level, {required bool isPerfect}) {
    final count = isPerfect ? 14 : 8;
    for (var i = 0; i < count; i++) {
      final atLeftEdge = i.isEven;
      final edgeX = atLeftEdge ? left : left + width;
      final spread = (_rng.nextDouble() - 0.5) * (isPerfect ? 0.18 : 0.08);
      particles.add(
        LandingParticle(
          x: (edgeX + spread).clamp(0.02, 0.98),
          y: level.toDouble(),
          vx: (atLeftEdge ? -1 : 1) * (0.12 + _rng.nextDouble() * 0.25),
          vy: -(0.35 + _rng.nextDouble() * 0.55),
          size: isPerfect ? 3.2 + _rng.nextDouble() * 2.6 : 2.2 + _rng.nextDouble() * 2.0,
          isGold: isPerfect,
        ),
      );
    }
  }

  StackDropOutcome drop() {
    if (isOver) return StackDropOutcome.missed;
    if (isPaused) isPaused = false;

    final prev = tower.last;
    final delta = activeLeft - prev.left;
    final level = tower.length;

    dropFromLeft = activeLeft;
    dropFromWidth = activeWidth;
    dropAnimProgress = 0.0;

    if (delta.abs() <= perfectTolerance) {
      // Perfect alignment — snap cleanly onto previous container.
      tower.add(StackBlock(prev.left, prev.width, _nextColorIndex));
      perfectStreak++;
      final bonus = perfectStreak >= 2 ? (perfectStreak - 1).clamp(1, 5) : 0;
      score += 1 + bonus;
      comboBonus += bonus;
      lastDropBonus = bonus;
      if (score > bestScore) bestScore = score;
      lastOutcome = StackDropOutcome.perfect;
      _spawnParticles(prev.left, prev.width, level, isPerfect: true);
      _advanceCrane(prev.left, prev.width);
      return StackDropOutcome.perfect;
    }

    final overlapLeft = math.max(activeLeft, prev.left);
    final overlapRight = math.min(activeLeft + activeWidth, prev.right);
    final overlapWidth = overlapRight - overlapLeft;

    if (overlapWidth <= 0.01) {
      falling.add(
        FallingSlice(
          activeLeft,
          activeWidth,
          level,
          _nextColorIndex,
          vx: delta >= 0 ? 0.14 : -0.14,
          vy: 0.45,
          angularVelocity: delta >= 0 ? 2.4 : -2.4,
        ),
      );
      _triggerBuildingCollapse(tiltSign: delta >= 0 ? 1.0 : -1.0);
      isOver = true;
      perfectStreak = 0;
      lastDropBonus = 0;
      lastOutcome = StackDropOutcome.missed;
      return StackDropOutcome.missed;
    }

    // Trim overhanging portion and animate it tumbling off the tower.
    if (activeLeft < prev.left) {
      final cutWidth = prev.left - activeLeft;
      falling.add(
        FallingSlice(
          activeLeft,
          cutWidth,
          level,
          _nextColorIndex,
          vx: -0.24,
          vy: 0.25,
          angularVelocity: -3.2,
        ),
      );
    }
    if (activeLeft + activeWidth > prev.right) {
      final cutWidth = (activeLeft + activeWidth) - prev.right;
      falling.add(
        FallingSlice(
          prev.right,
          cutWidth,
          level,
          _nextColorIndex,
          vx: 0.24,
          vy: 0.25,
          angularVelocity: 3.2,
        ),
      );
    }

    tower.add(StackBlock(overlapLeft, overlapWidth, _nextColorIndex));
    perfectStreak = 0;
    lastDropBonus = 0;
    score++;
    if (score > bestScore) bestScore = score;
    lastOutcome = StackDropOutcome.placed;

    // Trigger tower wobble proportional to misalignment.
    final normalizedMiss = (delta.abs() / activeWidth).clamp(0.05, 0.9);
    wobbleAmplitude = (0.008 + normalizedMiss * 0.022).clamp(0.0, 0.032);
    wobblePhase = 0.0;

    _spawnParticles(overlapLeft, overlapWidth, level, isPerfect: false);
    _advanceCrane(overlapLeft, overlapWidth);
    return StackDropOutcome.placed;
  }

  void _triggerBuildingCollapse({required double tiltSign}) {
    collapsedSections.clear();
    collapseTimer = 0.0;
    // Top-down chain reaction: upper floors break away first, lower floors follow.
    for (var i = 1; i < tower.length; i++) {
      final b = tower[i];
      final fromTop = (tower.length - 1 - i);
      final spread = (i.isEven ? 1.0 : 0.72) * tiltSign;
      collapsedSections.add(
        CollapsedSection(
          left: b.left,
          width: b.width,
          level: i,
          colorIndex: b.colorIndex,
          delay: fromTop * 0.065,
          vx: spread * (0.14 + (i % 3) * 0.07),
          vy: 0.15 + fromTop * 0.08,
          angularVelocity: spread * (1.8 + (i % 3) * 0.55),
        ),
      );
    }
    wobbleAmplitude = 0.04;
    wobblePhase = 0.0;
  }

  void _advanceCrane(double placedLeft, double placedWidth) {
    activeWidth = placedWidth;
    _nextColorIndex++;
    speed = math.min(_maxSpeed, speed + _speedStep);
    if (placedLeft > 0.5 - activeWidth / 2) {
      activeLeft = 0.0;
      _direction = 1;
    } else {
      activeLeft = 1.0 - activeWidth;
      _direction = -1;
    }
  }
}
