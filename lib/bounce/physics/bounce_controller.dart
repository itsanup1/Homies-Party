import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../bounce_vec2.dart';
import '../levels/level_catalog.dart';
import '../models/bounce_models.dart';
import '../models/level_data.dart';
import 'bounce_physics.dart';

/// Finite state machine phases for the Bounce gameplay lifecycle.
enum BouncePlayState {
  ready,
  playing,
  paused,
  dead,
  completed,
  gameOver,
}

/// Headless controller managing the gameplay loop, level progression,
/// checkpoint saves, hazard collisions, and input processing.
class BounceController extends ChangeNotifier {
  final BouncePhysics physics;

  late BounceLevelData _currentLevel;
  late BallState _ballState;

  BouncePlayState _playState = BouncePlayState.ready;
  int _hearts = 3;
  static const int maxHearts = 3;

  final Set<String> _collectedItemIds = {};
  BounceCheckpoint? _activeCheckpoint;
  double _elapsedTime = 0.0;
  double _respawnTimer = 0.0;
  double _invulnerabilityTimer = 0.0;

  double _horizontalInput = 0.0;
  bool _jumpPressed = false;

  /// Optional event callbacks for audio / tactile haptics / visual hooks
  VoidCallback? onJump;
  VoidCallback? onSpringboard;
  VoidCallback? onCollectibleCollected;
  VoidCallback? onDamage;
  VoidCallback? onLevelCompleted;
  void Function(BounceVec2 pos, double impactSpeed)? onLanding;

  BounceController({
    this.physics = const BouncePhysics(),
    int initialLevel = 1,
  }) {
    loadLevel(initialLevel);
  }

  // Getters
  BounceLevelData get currentLevel => _currentLevel;
  BallState get ballState => _ballState;
  BouncePlayState get playState => _playState;
  int get hearts => _hearts;
  int get collectedStarsCount => _collectedItemIds.length;
  Set<String> get collectedItemIds => Set.unmodifiable(_collectedItemIds);
  BounceCheckpoint? get activeCheckpoint => _activeCheckpoint;
  double get elapsedTime => _elapsedTime;
  double get invulnerabilityTimer => _invulnerabilityTimer;
  bool get isInvulnerable => _invulnerabilityTimer > 0.0;
  double get horizontalInput => _horizontalInput;
  bool get jumpPressed => _jumpPressed;

  bool get isPlaying => _playState == BouncePlayState.playing;
  bool get isPaused => _playState == BouncePlayState.paused;
  bool get isCompleted => _playState == BouncePlayState.completed;
  bool get isGameOver => _playState == BouncePlayState.gameOver;
  bool get isDead => _playState == BouncePlayState.dead;

  /// Loads and prepares a level for play from catalog level number.
  void loadLevel(int levelNumber) {
    loadLevelData(LevelCatalog.getLevel(levelNumber));
  }

  /// Loads an explicit level specification into the controller.
  void loadLevelData(BounceLevelData level) {
    _currentLevel = level;
    _ballState = BallState.initial(_currentLevel.spawnPoint);
    _hearts = maxHearts;
    _collectedItemIds.clear();
    _activeCheckpoint = null;
    _elapsedTime = 0.0;
    _respawnTimer = 0.0;
    _invulnerabilityTimer = 0.0;
    _horizontalInput = 0.0;
    _jumpPressed = false;
    _playState = BouncePlayState.ready;
    notifyListeners();
  }

  /// Begins active gameplay.
  void start() {
    if (_playState == BouncePlayState.ready || _playState == BouncePlayState.paused) {
      _playState = BouncePlayState.playing;
      notifyListeners();
    }
  }

  /// Pauses the game loop.
  void pause() {
    if (_playState == BouncePlayState.playing || _playState == BouncePlayState.ready) {
      _playState = BouncePlayState.paused;
      notifyListeners();
    }
  }

  /// Resumes from pause.
  void resume() {
    if (_playState == BouncePlayState.paused) {
      _playState = BouncePlayState.playing;
      notifyListeners();
    }
  }

  /// Toggles between playing and paused.
  void togglePause() {
    if (_playState == BouncePlayState.playing || _playState == BouncePlayState.ready) {
      pause();
    } else if (_playState == BouncePlayState.paused) {
      resume();
    }
  }

  /// Completely resets the current level back to start.
  void restartLevel() {
    loadLevel(_currentLevel.levelNumber);
    start();
  }

  /// Advances to the next level in the catalog, or restarts Level 1 if on final level.
  void nextLevel() {
    final nextNum = _currentLevel.levelNumber < LevelCatalog.totalLevels
        ? _currentLevel.levelNumber + 1
        : 1;
    loadLevel(nextNum);
    start();
  }

  /// Sets continuous horizontal player input in range [-1.0 (left), +1.0 (right)].
  void setHorizontalInput(double input) {
    _horizontalInput = input.clamp(-1.0, 1.0);
  }

  /// Sets the jump button state.
  void setJumpPressed(bool pressed) {
    _jumpPressed = pressed;
  }

  /// Respawns the ball at the last triggered checkpoint or level spawn origin.
  void respawnAtCheckpoint() {
    final spawnPos = _activeCheckpoint != null
        ? _activeCheckpoint!.position
        : _currentLevel.spawnPoint;

    _ballState = BallState.initial(spawnPos);
    _playState = BouncePlayState.playing;
    _invulnerabilityTimer = 1.5; // 1.5 seconds of respawn invulnerability
    _horizontalInput = 0.0;
    _jumpPressed = false;
    notifyListeners();
  }

  void _handleDeath() {
    _hearts = (_hearts - 1).clamp(0, maxHearts);
    _playState = BouncePlayState.dead;
    _respawnTimer = 0.65; // 650 ms death particle delay
    _ballState = _ballState.copyWith(
      velocity: BounceVec2.zero,
      movementState: BallMovementState.idle,
    );
    onDamage?.call();
    notifyListeners();
  }

  /// Advances the simulation by [dt] seconds.
  void update(double dt) {
    if (_playState == BouncePlayState.dead) {
      _respawnTimer -= dt;
      if (_respawnTimer <= 0.0) {
        if (_hearts > 0) {
          respawnAtCheckpoint();
        } else {
          _playState = BouncePlayState.gameOver;
          notifyListeners();
        }
      } else {
        notifyListeners();
      }
      return;
    }

    if (_playState != BouncePlayState.playing) {
      return;
    }

    _elapsedTime += dt;
    if (_invulnerabilityTimer > 0.0) {
      _invulnerabilityTimer = (_invulnerabilityTimer - dt).clamp(0.0, 10.0);
    }

    final prevVy = _ballState.velocity.y;
    final wasGrounded = _ballState.isGrounded;
    final prevTime = (_elapsedTime - dt).clamp(0.0, _elapsedTime);

    // 0. Build combined solid platforms (static + moving + solid collapsing + swinging + crates + falling blocks)
    final dynamicPlatforms = <RectPlatform>[
      ..._currentLevel.platforms,
      for (final mp in _currentLevel.movingPlatforms) mp.rectAt(_elapsedTime),
      for (final cp in _currentLevel.collapsingPlatforms)
        if (cp.isSolid) cp.rect,
      for (final sp in _currentLevel.swingingPlatforms) sp.rectAt(_elapsedTime),
      for (final cr in _currentLevel.crates) cr.rect,
      for (final fb in _currentLevel.fallingBlocks) fb.rect,
    ];

    // 1. Physics update with coyote time, jump buffering, and springboard resolution
    _ballState = physics.update(
      _ballState,
      dynamicPlatforms,
      horizontalInput: _horizontalInput,
      jumpPressed: _jumpPressed,
      dt: dt,
      onJumpInitiated: () => onJump?.call(),
      onPlatformHit: (platform) {
        if (platform.isSpringboard) {
          onSpringboard?.call();
        }
      },
    );

    // Carry ball along moving or swinging platforms when standing on them
    if (_ballState.isGrounded) {
      for (final mp in _currentLevel.movingPlatforms) {
        final rNow = mp.rectAt(_elapsedTime);
        final rPrev = mp.rectAt(prevTime);
        if (_ballState.position.x >= rNow.left - 4 &&
            _ballState.position.x <= rNow.right + 4 &&
            (_ballState.position.y + _ballState.radius - rNow.top).abs() < 8.0) {
          _ballState = _ballState.copyWith(
            position: BounceVec2(
              _ballState.position.x + (rNow.left - rPrev.left),
              _ballState.position.y + (rNow.top - rPrev.top),
            ),
          );
        }
      }
      for (final sp in _currentLevel.swingingPlatforms) {
        final rNow = sp.rectAt(_elapsedTime);
        final rPrev = sp.rectAt(prevTime);
        if (_ballState.position.x >= rNow.left - 4 &&
            _ballState.position.x <= rNow.right + 4 &&
            (_ballState.position.y + _ballState.radius - rNow.top).abs() < 10.0) {
          _ballState = _ballState.copyWith(
            position: BounceVec2(
              _ballState.position.x + (rNow.left - rPrev.left),
              _ballState.position.y + (rNow.top - rPrev.top),
            ),
          );
        }
      }
    }

    // Update collapsing platforms
    if (_currentLevel.collapsingPlatforms.isNotEmpty) {
      final updatedCP = <CollapsingPlatform>[];
      for (final cp in _currentLevel.collapsingPlatforms) {
        var cur = cp;
        if (!cur.triggered &&
            _ballState.isGrounded &&
            _ballState.position.x >= cur.left - 2 &&
            _ballState.position.x <= cur.left + cur.width + 2 &&
            (_ballState.position.y + _ballState.radius - cur.top).abs() < 8.0) {
          cur = cur.copyWith(triggered: true, timer: 0.0);
        } else if (cur.triggered) {
          final nextT = cur.timer + dt;
          if (nextT >= 3.0) {
            cur = cur.copyWith(triggered: false, timer: 0.0, fallOffset: 0.0);
          } else {
            final fall = nextT > 0.45 ? (nextT - 0.45) * (nextT - 0.45) * 420.0 : 0.0;
            cur = cur.copyWith(timer: nextT, fallOffset: fall);
          }
        }
        updatedCP.add(cur);
      }
      _currentLevel = _currentLevel.copyWith(collapsingPlatforms: updatedCP);
    }

    // Update physics-based seesaws (tilt with ball weight & apply slope)
    if (_currentLevel.seesaws.isNotEmpty) {
      final updatedSeesaws = <SeesawPlatform>[];
      for (final sw in _currentLevel.seesaws) {
        final dx = _ballState.position.x - sw.pivot.x;
        final surfaceY = sw.surfaceYAt(_ballState.position.x);
        final onSeesaw = dx.abs() <= sw.halfLength &&
            _ballState.velocity.y >= -20.0 &&
            (_ballState.position.y + _ballState.radius - surfaceY).abs() <= 14.0;
        var angVel = sw.angularVelocity;
        if (onSeesaw) {
          angVel += (dx / sw.halfLength) * 2.8 * dt;
          _ballState = _ballState.copyWith(
            position: BounceVec2(_ballState.position.x, surfaceY - _ballState.radius),
            velocity: BounceVec2(
              _ballState.velocity.x + math.sin(sw.angle) * 360.0 * dt,
              0.0,
            ),
            isGrounded: true,
            coyoteTimer: 0.0,
          );
        } else {
          // Gentle restoring torque toward level
          angVel += (-sw.angle * 1.4) * dt;
        }
        angVel *= math.exp(-dt * 3.0);
        final nextAngle = (sw.angle + angVel * dt).clamp(-0.36, 0.36);
        updatedSeesaws.add(sw.copyWith(angle: nextAngle, angularVelocity: angVel));
      }
      _currentLevel = _currentLevel.copyWith(seesaws: updatedSeesaws);
    }

    // Update pushable wooden crates
    if (_currentLevel.crates.isNotEmpty) {
      final updatedCrates = <PushableCrate>[];
      for (final cr in _currentLevel.crates) {
        var cx = cr.position.x;
        var cy = cr.position.y;
        var cvx = cr.vx * math.exp(-dt * 6.0);
        var cvy = cr.vy + 780.0 * dt;

        // Horizontal push from ball
        final ballCenter = _ballState.position;
        if ((ballCenter.y - (cy + cr.size * 0.5)).abs() < cr.size * 0.6) {
          final distX = ballCenter.x - (cx + cr.size * 0.5);
          final minD = _ballState.radius + cr.size * 0.5;
          if (distX.abs() < minD + 2.0) {
            cvx = (distX < 0 ? 1.0 : -1.0) * math.max(95.0, _ballState.velocity.x.abs() * 0.7);
          }
        }
        cx = (cx + cvx * dt).clamp(10.0, _currentLevel.width - cr.size - 10.0);
        cy += cvy * dt;
        for (final p in _currentLevel.platforms) {
          if (cx + cr.size > p.left && cx < p.right && cy + cr.size >= p.top && cy + cr.size <= p.top + 28.0 && cvy >= 0) {
            cy = p.top - cr.size;
            cvy = 0.0;
          }
        }
        updatedCrates.add(cr.copyWith(position: BounceVec2(cx, cy), vx: cvx, vy: cvy));
      }
      _currentLevel = _currentLevel.copyWith(crates: updatedCrates);
    }

    // Update falling stone blocks
    if (_currentLevel.fallingBlocks.isNotEmpty) {
      final updatedFB = <FallingBlock>[];
      for (final fb in _currentLevel.fallingBlocks) {
        var cur = fb;
        final dx = (_ballState.position.x - (cur.left + cur.width * 0.5)).abs();
        if (!cur.triggered && dx < cur.width * 1.1 && _ballState.position.y > cur.startTop) {
          cur = cur.copyWith(triggered: true, vy: 40.0);
        } else if (cur.triggered) {
          if (cur.currentTop < cur.startTop + cur.maxFallDistance) {
            final nvy = cur.vy + 760.0 * dt;
            final ntop = math.min(cur.startTop + cur.maxFallDistance, cur.currentTop + nvy * dt);
            cur = cur.copyWith(currentTop: ntop, vy: nvy);
          } else {
            final rt = cur.resetTimer + dt;
            if (rt >= 2.8) {
              cur = cur.copyWith(triggered: false, currentTop: cur.startTop, vy: 0.0, resetTimer: 0.0);
            } else {
              cur = cur.copyWith(resetTimer: rt);
            }
          }
        }
        updatedFB.add(cur);
      }
      _currentLevel = _currentLevel.copyWith(fallingBlocks: updatedFB);
    }

    // Rotating wooden cross spinners deflection
    for (final sp in _currentLevel.spinners) {
      final dist = _ballState.position.distanceTo(sp.center);
      if (dist < sp.armLength + _ballState.radius && dist > 4.0) {
        final a = sp.angleAt(_elapsedTime);
        for (int k = 0; k < 2; k++) {
          final armAngle = a + k * math.pi * 0.5;
          final dir = BounceVec2(math.cos(armAngle), math.sin(armAngle));
          final rel = _ballState.position - sp.center;
          final proj = rel.dot(dir);
          if (proj.abs() <= sp.armLength) {
            final perp = rel - dir * proj;
            final minPerp = sp.armThickness * 0.5 + _ballState.radius;
            if (perp.length < minPerp && perp.length > 0.001) {
              final n = perp.normalized();
              _ballState = _ballState.copyWith(
                position: _ballState.position + n * (minPerp - perp.length),
                velocity: _ballState.velocity + n * 160.0,
              );
            }
          }
        }
      }
    }

    // Detect landing impact for particle effect
    if (!wasGrounded && _ballState.isGrounded && prevVy > 200.0) {
      onLanding?.call(_ballState.position, prevVy);
    }

    final ballCenter = _ballState.position;
    final ballRadius = _ballState.radius;

    // 2. Check lethal hazards, crushers & enemies (ignored while invulnerable)
    if (!isInvulnerable) {
      for (final hazard in _currentLevel.hazards) {
        if (hazard.checkCollision(ballCenter, ballRadius, _elapsedTime)) {
          _handleDeath();
          return;
        }
      }
      for (final cr in _currentLevel.crushers) {
        final sb = cr.spikeBoxAt(_elapsedTime);
        final cx = ballCenter.x.clamp(sb.left, sb.right);
        final cy = ballCenter.y.clamp(sb.top, sb.bottom);
        final diff = ballCenter - BounceVec2(cx, cy);
        if (diff.lengthSquared <= (ballRadius * 0.85) * (ballRadius * 0.85)) {
          _handleDeath();
          return;
        }
      }
      for (final en in _currentLevel.enemies) {
        if (en.checkCollision(ballCenter, ballRadius, _elapsedTime)) {
          _handleDeath();
          return;
        }
      }
    }

    // 3. Check bottomless pit / abyss (falling off the bottom of the level)
    if (ballCenter.y > _currentLevel.height + 60.0) {
      _handleDeath();
      return;
    }

    // 4. Check collectibles
    bool collectedAny = false;
    final updatedCollectibles = <BounceCollectible>[];

    for (final item in _currentLevel.collectibles) {
      if (!_collectedItemIds.contains(item.id) &&
          item.checkCollected(ballCenter, ballRadius)) {
        _collectedItemIds.add(item.id);
        collectedAny = true;
        updatedCollectibles.add(item.copyWith(isCollected: true));
        onCollectibleCollected?.call();
      } else {
        updatedCollectibles.add(item);
      }
    }

    if (collectedAny) {
      _currentLevel = _currentLevel.copyWith(collectibles: updatedCollectibles);
    }

    // 5. Check checkpoints
    final updatedCheckpoints = <BounceCheckpoint>[];
    for (final cp in _currentLevel.checkpoints) {
      if (!cp.isActivated && cp.checkTriggered(ballCenter, ballRadius)) {
        final activated = cp.copyWith(isActivated: true);
        _activeCheckpoint = activated;
        updatedCheckpoints.add(activated);
      } else {
        updatedCheckpoints.add(cp);
      }
    }
    _currentLevel = _currentLevel.copyWith(checkpoints: updatedCheckpoints);

    // 6. Check exit portal
    if (_currentLevel.exitPortal.checkReached(ballCenter, ballRadius)) {
      _playState = BouncePlayState.completed;
      _ballState = _ballState.copyWith(
        velocity: BounceVec2.zero,
        movementState: BallMovementState.idle,
      );
      onLevelCompleted?.call();
      notifyListeners();
      return;
    }

    notifyListeners();
  }
}
