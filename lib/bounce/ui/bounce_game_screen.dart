import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../services/sound_service.dart';
import '../../ui/app_palette.dart';
import '../../ui/app_text_styles.dart';
import '../bounce_config.dart';
import '../bounce_vec2.dart';
import '../levels/level_catalog.dart';
import '../models/bounce_particle.dart';
import '../physics/bounce_controller.dart';
import '../services/bounce_progress_service.dart';
import 'bounce_art_atlas.dart';
import 'bounce_controls_widget.dart';
import 'bounce_dialogs.dart';
import 'bounce_hud_widget.dart';
import 'bounce_level_select_screen.dart';
import 'bounce_sprite_world_painter.dart';

/// The master playable game screen for the Bounce platformer.
/// Houses the Ticker physics loop, smooth camera lerping with vertical dead-zone,
/// keyboard & mobile touch input handling, CustomPainter world rendering,
/// WidgetsBindingObserver lifecycle auto-pausing, and victory dialogs.
class BounceGameScreen extends StatefulWidget {
  final BounceController? controller;
  final int initialLevel;

  const BounceGameScreen({
    super.key,
    this.controller,
    this.initialLevel = 1,
  });

  @override
  State<BounceGameScreen> createState() => _BounceGameScreenState();
}

class _BounceGameScreenState extends State<BounceGameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final BounceController _controller;
  late final bool _internalController;
  late final Ticker _ticker;
  final BounceParticleSystem _particleSystem = BounceParticleSystem();

  final FocusNode _focusNode = FocusNode();
  final Set<LogicalKeyboardKey> _pressedKeys = {};

  Duration _lastTickTime = Duration.zero;
  BounceVec2 _cameraOffset = BounceVec2.zero;
  bool _cameraInitialized = false;
  int? _campaignTotalStars;
  double? _campaignTotalTime;
  String? _prevCheckpointId;
  bool _prevGameOver = false;
  int _pickupCombo = 0;

  @override
  void initState() {
    super.initState();
    BounceArtAtlas.instance.preload();
    SoundService.instance.preloadGame('bounce');
    SoundService.instance.play('bounce_start');
    WidgetsBinding.instance.addObserver(this);

    if (widget.controller != null) {
      _controller = widget.controller!;
      _internalController = false;
    } else {
      _controller = BounceController(initialLevel: widget.initialLevel);
      _internalController = true;
    }

    _controller.addListener(_onControllerChanged);
    _controller.onJump = () {
      HapticFeedback.lightImpact();
      final levelH = _controller.currentLevel.height.clamp(1.0, 10000.0);
      final heightRatio = 1.0 - (_controller.ballState.position.y / levelH).clamp(0.0, 1.0);
      final boingId = heightRatio < 0.36
          ? 'bounce_boing_low'
          : (heightRatio < 0.72 ? 'bounce_boing_med' : 'bounce_boing_high');
      SoundService.instance.play(boingId);
      _particleSystem.spawnJumpPuff(_controller.ballState.position);
    };
    _controller.onSpringboard = () {
      HapticFeedback.mediumImpact();
      SoundService.instance.play('bounce_boing_high');
      _particleSystem.spawnSpringboardSparks(_controller.ballState.position);
    };
    _controller.onCollectibleCollected = () {
      HapticFeedback.selectionClick();
      _pickupCombo = (_pickupCombo % 5) + 1;
      SoundService.instance.playEscalating('bounce_pickup', _pickupCombo, 5);
      _particleSystem.spawnStarSparkles(_controller.ballState.position);
    };
    _controller.onDamage = () {
      HapticFeedback.heavyImpact();
      _pickupCombo = 0;
      SoundService.instance.play('bounce_hazard');
      _particleSystem.spawnDeathBurst(_controller.ballState.position);
    };
    _controller.onLanding = (pos, impactSpeed) {
      _particleSystem.spawnDust(pos);
    };
    _controller.onLevelCompleted = () async {
      HapticFeedback.mediumImpact();
      SoundService.instance.play('bounce_win');
      await BounceProgressService.recordLevelCompletion(
        levelNumber: _controller.currentLevel.levelNumber,
        starsEarned: _controller.collectedStarsCount,
        elapsedTimeSeconds: _controller.elapsedTime,
      );
      if (_controller.currentLevel.levelNumber >= LevelCatalog.totalLevels) {
        final totalStars = await BounceProgressService.getTotalStarsEarned();
        final totalTime = await BounceProgressService.getTotalBestTime();
        if (mounted) {
          setState(() {
            _campaignTotalStars = totalStars;
            _campaignTotalTime = totalTime > 0.0 ? totalTime : _controller.elapsedTime;
          });
        }
      }
    };

    // If external controller was provided and already playing, continue; otherwise ready for tap-to-start
    if (widget.controller != null && widget.controller!.isPlaying) {
      // Keep playing
    } else {
      // In ready state for Tap-to-Start
    }

    // Camera will snap cleanly to the level viewport on first layout
    _cameraInitialized = false;

    _ticker = createTicker(_onTick);
    _ticker.start();
  }

  void _onControllerChanged() {
    final cpId = _controller.activeCheckpoint?.id;
    if (cpId != null && cpId != _prevCheckpointId) {
      _prevCheckpointId = cpId;
      SoundService.instance.play('bounce_checkpoint');
    }
    if (_controller.isGameOver && !_prevGameOver) {
      SoundService.instance.play('bounce_lose');
    }
    _prevGameOver = _controller.isGameOver;
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      if (_controller.isPlaying) {
        _controller.pause();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _controller.removeListener(_onControllerChanged);
    _focusNode.dispose();
    if (_internalController) {
      _controller.dispose();
    }
    SoundService.instance.stopAll();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_lastTickTime == Duration.zero) {
      _lastTickTime = elapsed;
      return;
    }

    final double rawDt = (elapsed - _lastTickTime).inMicroseconds / 1000000.0;
    final double dt = math.min(rawDt, BounceConfig.maxFrameDelta);
    _lastTickTime = elapsed;

    if (!mounted) return;

    // Advance controller game simulation and particle system
    _controller.update(dt);
    _particleSystem.update(dt);
  }

  void _onReplay() {
    _campaignTotalStars = null;
    _campaignTotalTime = null;
    _cameraInitialized = false;
    _controller.restartLevel();
  }

  void _onNextLevel() {
    _campaignTotalStars = null;
    _campaignTotalTime = null;
    _cameraInitialized = false;
    _controller.nextLevel();
  }

  void _handleKeyEvent(KeyEvent event) {
    if (_controller.playState == BouncePlayState.ready) {
      _controller.start();
    }

    if (event is KeyDownEvent) {
      _pressedKeys.add(event.logicalKey);
      if (event.logicalKey == LogicalKeyboardKey.keyR) {
        _controller.restartLevel();
      } else if (event.logicalKey == LogicalKeyboardKey.escape ||
          event.logicalKey == LogicalKeyboardKey.keyP) {
        _controller.togglePause();
      }
    } else if (event is KeyUpEvent) {
      _pressedKeys.remove(event.logicalKey);
    }

    // Evaluate keyboard horizontal input
    double horizontal = 0.0;
    if (_pressedKeys.contains(LogicalKeyboardKey.arrowLeft) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyA)) {
      horizontal -= 1.0;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.arrowRight) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyD)) {
      horizontal += 1.0;
    }

    final jumpPressed = _pressedKeys.contains(LogicalKeyboardKey.arrowUp) ||
        _pressedKeys.contains(LogicalKeyboardKey.space) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyW);

    _controller.setHorizontalInput(horizontal);
    _controller.setJumpPressed(jumpPressed);
  }

  void _openLevelSelect() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const BounceLevelSelectScreen()),
    );
  }

  BounceVec2 _calculateCameraOffset(Size viewportSize) {
    final ballPos = _controller.ballState.position;
    final level = _controller.currentLevel;

    // Look-ahead horizontal shift based on current horizontal velocity
    final lookAhead = (_controller.ballState.velocity.x / 200.0).clamp(-1.0, 1.0) * 45.0;

    final targetX = ballPos.x - (viewportSize.width / 2.0) + lookAhead;

    // Smooth vertical camera dead-zone (±42px) to prevent disorienting screen bounce during hops
    final idealY = ballPos.y - (viewportSize.height / 2.0);
    final double targetY;
    if ((idealY - _cameraOffset.y).abs() <= 42.0) {
      targetY = _cameraOffset.y; // Keep vertical camera steady within dead-zone
    } else if (idealY > _cameraOffset.y) {
      targetY = idealY - 42.0;
    } else {
      targetY = idealY + 42.0;
    }

    // Clamp camera within level bounds; vertically center short levels on tall portrait screens
    final maxCamX = math.max(0.0, level.width - viewportSize.width);
    final double minCamY;
    final double maxCamY;
    if (level.height < viewportSize.height) {
      final centeredY = -(viewportSize.height - level.height) * 0.5;
      minCamY = centeredY;
      maxCamY = centeredY;
    } else {
      minCamY = 0.0;
      maxCamY = level.height - viewportSize.height;
    }

    final clampedTargetX = targetX.clamp(0.0, maxCamX);
    final clampedTargetY = targetY.clamp(minCamY, maxCamY);

    if (!_cameraInitialized) {
      _cameraInitialized = true;
      return BounceVec2(clampedTargetX, clampedTargetY);
    }

    // Smooth lerp camera tracking (speed ~6.5)
    final lerpX = _cameraOffset.x + (clampedTargetX - _cameraOffset.x) * 0.14;
    final lerpY = _cameraOffset.y + (clampedTargetY - _cameraOffset.y) * 0.14;

    return BounceVec2(lerpX, lerpY);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.backgroundBottom,
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (_, event) {
          _handleKeyEvent(event);
          return KeyEventResult.handled;
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
            _cameraOffset = _calculateCameraOffset(viewportSize);

            return Stack(
              children: [
                // 1. Interactive 2D Game Canvas with RepaintBoundary optimization
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: BounceSpriteWorldPainter(
                        level: _controller.currentLevel,
                        ball: _controller.ballState,
                        cameraOffset: _cameraOffset,
                        elapsedTime: _controller.elapsedTime,
                        isInvulnerable: _controller.isInvulnerable,
                        particles: _particleSystem.particles,
                        isDamaged: _controller.isDead || _controller.isGameOver,
                        isCelebrating: _controller.isCompleted,
                      ),
                    ),
                  ),
                ),

                // 2. Tap-To-Start Overlay (rendered behind HUD and controls)
                if (_controller.playState == BouncePlayState.ready)
                  Positioned.fill(
                    child: GestureDetector(
                      key: const Key('bounce_tap_to_start'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _controller.start(),
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.35),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 14.0),
                                decoration: BoxDecoration(
                                  color: AppPalette.panel,
                                  borderRadius: BorderRadius.circular(30.0),
                                  border: Border.all(color: AppPalette.ink, width: 2.5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppPalette.candy.withValues(alpha: 0.45),
                                      blurRadius: 18.0,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.touch_app_rounded, color: AppPalette.candy, size: 28.0),
                                    const SizedBox(width: 10.0),
                                    Text(
                                      'TAP TO BOUNCE',
                                      style: AppTextStyles.heading.copyWith(
                                        color: Colors.white,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12.0),
                              Text(
                                'Tap anywhere or press Space / W to begin',
                                style: AppTextStyles.caption.copyWith(color: AppPalette.cream),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // 3. Mobile Touch Controls (Bottom Overlay)
                if (_controller.isPlaying || _controller.playState == BouncePlayState.ready)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: BounceControlsWidget(controller: _controller),
                  ),

                // 4. Heads-Up Display (Top Overlay, fully clickable)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: BounceHudWidget(
                    controller: _controller,
                    onPause: _controller.togglePause,
                    onLevelSelect: _openLevelSelect,
                  ),
                ),

                // 5. Modal Overlay: Paused
                if (_controller.isPaused)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.65),
                      child: BouncePauseDialog(
                        onResume: _controller.resume,
                        onRestart: _controller.restartLevel,
                        onExit: () => Navigator.of(context).maybePop(),
                        onLevelSelect: _openLevelSelect,
                      ),
                    ),
                  ),

                // 6. Modal Overlay: Game Over
                if (_controller.isGameOver)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.75),
                      child: BounceGameOverDialog(
                        levelName: _controller.currentLevel.name,
                        onTryAgain: _onReplay,
                        onLevelSelect: _openLevelSelect,
                      ),
                    ),
                  ),

                // 7. Modal Overlay: Level Complete / Campaign Victory
                if (_controller.isCompleted)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.75),
                      child: _controller.currentLevel.levelNumber >= 5
                          ? BounceCampaignVictoryDialog(
                              totalStars: _campaignTotalStars ?? _controller.collectedStarsCount,
                              totalTime: _campaignTotalTime ?? _controller.elapsedTime,
                              onLevelSelect: _openLevelSelect,
                              onReplay: _onReplay,
                            )
                          : BounceLevelCompleteDialog(
                              levelNumber: _controller.currentLevel.levelNumber,
                              levelName: _controller.currentLevel.name,
                              starsCollected: _controller.collectedStarsCount,
                              totalStars: _controller.currentLevel.collectibles.length,
                              elapsedTime: _controller.elapsedTime,
                              onNextLevel: _onNextLevel,
                              onReplay: _onReplay,
                              onLevelSelect: _openLevelSelect,
                            ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
