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

    // 1. Physics update with coyote time, jump buffering, and springboard resolution
    _ballState = physics.update(
      _ballState,
      _currentLevel.platforms,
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

    // Detect landing impact for particle effect
    if (!wasGrounded && _ballState.isGrounded && prevVy > 200.0) {
      onLanding?.call(_ballState.position, prevVy);
    }

    final ballCenter = _ballState.position;
    final ballRadius = _ballState.radius;

    // 2. Check lethal hazards (ignored while invulnerable)
    if (!isInvulnerable) {
      for (final hazard in _currentLevel.hazards) {
        if (hazard.checkCollision(ballCenter, ballRadius, _elapsedTime)) {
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
