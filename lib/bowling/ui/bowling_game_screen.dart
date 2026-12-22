import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/sound_service.dart';
import '../ai/bowling_ai.dart';
import '../bowling_config.dart';
import '../logic/bowling_scoring.dart';
import '../models/bowling_models.dart';
import '../physics/bowling_physics.dart';
import '../rendering/bowling_lane_painter.dart';
import 'bowling_dialogs.dart';

class BowlingGameScreen extends StatefulWidget {
  final bool isVsComputer;
  final List<BowlingPlayer>? initialPlayers;
  final List<BowlingPin>? initialPins;
  final BowlingBall? initialBall;
  final int? initialFrameIndex;
  final int? initialRollInFrame;
  final int? initialPlayerIndex;
  final bool? initialIsAiming;
  final double? initialAimAngle;
  final double? initialSpinHook;
  final String? initialStatusBanner;

  const BowlingGameScreen({
    super.key,
    this.isVsComputer = false,
    this.initialPlayers,
    this.initialPins,
    this.initialBall,
    this.initialFrameIndex,
    this.initialRollInFrame,
    this.initialPlayerIndex,
    this.initialIsAiming,
    this.initialAimAngle,
    this.initialSpinHook,
    this.initialStatusBanner,
  });

  @override
  State<BowlingGameScreen> createState() => _BowlingGameScreenState();
}

class _BowlingGameScreenState extends State<BowlingGameScreen>
    with SingleTickerProviderStateMixin {
  late List<BowlingPlayer> _players;
  late List<BowlingPin> _pins;
  late BowlingBall _ball;
  late BowlingAI _ai;

  int _currentPlayerIndex = 0;
  int _currentFrameIndex = 0; // 0 to 3
  int _currentRollInFrame = 1; // 1, 2, or 3
  int _pinsStandingBeforeRoll = 10;

  bool _isRolling = false;
  bool _isSettling = false;
  bool _isAiming = false;
  double _aimAngle = 0.0;
  double _spinHook = 0.0;
  double _ballStartX = 0.0;

  Offset? _dragStart;
  Offset? _dragCurrent;
  DateTime? _dragStartTime;

  Timer? _simTimer;
  String? _statusBanner;
  Color _bannerColor = const Color(0xFFFBBF24);

  BowlingPlayer get _currentPlayer => _players[_currentPlayerIndex];
  bool get _isComputerTurn => _currentPlayer.isComputer;

  @override
  void initState() {
    super.initState();
    SoundService.instance.preloadGame('bowling');
    SoundService.instance.play('bowling_start');
    _ai = BowlingAI();
    _players = widget.initialPlayers ??
        [
          BowlingPlayer(id: 'p1', name: 'Player 1'),
          BowlingPlayer(
            id: 'p2',
            name: widget.isVsComputer ? 'Computer' : 'Player 2',
            isComputer: widget.isVsComputer,
          ),
        ];
    _pins = widget.initialPins ?? PinRackGenerator.createInitialRack();
    _ball = widget.initialBall ?? BowlingBall();

    _currentFrameIndex = widget.initialFrameIndex ?? 0;
    _currentRollInFrame = widget.initialRollInFrame ?? 1;
    _currentPlayerIndex = widget.initialPlayerIndex ?? 0;
    _isAiming = widget.initialIsAiming ?? false;
    _aimAngle = widget.initialAimAngle ?? 0.0;
    _spinHook = widget.initialSpinHook ?? 0.0;
    _statusBanner = widget.initialStatusBanner;

    _startSimLoop();
  }

  @override
  void dispose() {
    _simTimer?.cancel();
    SoundService.instance.stopAll();
    super.dispose();
  }

  void _startSimLoop() {
    _simTimer?.cancel();
    // 60Hz physics ticker
    _simTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (_isRolling) {
        _onPhysicsTick(0.016);
      }
    });
  }

  void _onPhysicsTick(double dt) {
    BowlingPhysics.step(_ball, _pins, dt);

    if (BowlingPhysics.isRollSettled(_ball, _pins) && !_isSettling) {
      _isSettling = true;
      Future.delayed(const Duration(milliseconds: 400), _onRollFinished);
    }

    if (mounted) setState(() {});
  }

  void _onRollFinished() {
    if (!mounted) return;

    final standingNow = BowlingPhysics.countStandingPins(_pins);
    final knockedThisRoll = (_pinsStandingBeforeRoll - standingNow).clamp(0, 10);

    final frame = _currentPlayer.frames[_currentFrameIndex];

    // Trigger haptics and bowling SFX
    if (knockedThisRoll == 10 && (_currentRollInFrame == 1 || _currentFrameIndex == 3)) {
      HapticFeedback.heavyImpact();
      SoundService.instance.play('bowling_strike');
    } else if (_currentRollInFrame >= 2 && standingNow == 0) {
      HapticFeedback.mediumImpact();
      SoundService.instance.play('bowling_spare');
    } else if (knockedThisRoll > 0) {
      HapticFeedback.mediumImpact();
      SoundService.instance.playVariant('bowling_pins_few', 2);
    } else {
      HapticFeedback.lightImpact();
      SoundService.instance.play('bowling_gutter');
    }

    // Record roll
    if (_currentRollInFrame == 1) {
      frame.roll1 = knockedThisRoll;
    } else if (_currentRollInFrame == 2) {
      frame.roll2 = knockedThisRoll;
    } else {
      frame.roll3 = knockedThisRoll;
    }

    // Recalculate scores
    BowlingScoring.recalculateScores(_currentPlayer.frames);

    // Show banner feedback
    if (knockedThisRoll == 10 && (_currentRollInFrame == 1 || _currentFrameIndex == 3)) {
      _showBanner('STRIKE! 🎳', const Color(0xFFFBBF24));
    } else if (_currentRollInFrame >= 2 && standingNow == 0) {
      _showBanner('SPARE! 💥', const Color(0xFF60A5FA));
    } else if (knockedThisRoll == 0) {
      _showBanner('GUTTER BALL! 🌊', const Color(0xFF94A3B8));
    } else {
      _showBanner('$knockedThisRoll PINS! 🎯', Colors.white);
    }

    // Determine next state
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      _advanceGameState(standingNow, knockedThisRoll);
    });
  }

  void _advanceGameState(int standingNow, int knockedThisRoll) {
    final frame = _currentPlayer.frames[_currentFrameIndex];

    if (_currentFrameIndex < BowlingConfig.totalFrames - 1) {
      // --- Frames 1 to 3 ---
      if (_currentRollInFrame == 1 && frame.isStrike) {
        // Strike: frame complete, advance to next player/frame
        _nextTurnAfterFrameComplete();
      } else if (_currentRollInFrame == 1) {
        // Open roll 1: prepare for roll 2
        _currentRollInFrame = 2;
        _pinsStandingBeforeRoll = standingNow;
        BowlingPhysics.clearKnockedPins(_pins);
        _resetBallForNextRoll();
        _isSettling = false;
        _isRolling = false;
        if (mounted) setState(() {});
        _checkAndTriggerComputerTurn();
      } else {
        // Roll 2 finished: frame complete
        _nextTurnAfterFrameComplete();
      }
    } else {
      // --- 4th Frame (Final Frame) ---
      if (_currentRollInFrame == 1) {
        _currentRollInFrame = 2;
        if (frame.roll1 == 10) {
          // Strike on roll 1: reset full fresh rack for roll 2
          _pins = PinRackGenerator.createInitialRack();
          _pinsStandingBeforeRoll = 10;
        } else {
          _pinsStandingBeforeRoll = standingNow;
          BowlingPhysics.clearKnockedPins(_pins);
        }
        _resetBallForNextRoll();
        _isSettling = false;
        _isRolling = false;
        if (mounted) setState(() {});
        _checkAndTriggerComputerTurn();
      } else if (_currentRollInFrame == 2) {
        if (frame.roll1 == 10 || (frame.roll1! + frame.roll2! == 10)) {
          // Earned bonus roll 3!
          _currentRollInFrame = 3;
          // If spare or strike on roll 2, reset rack
          if (standingNow == 0 || frame.roll2 == 10) {
            _pins = PinRackGenerator.createInitialRack();
            _pinsStandingBeforeRoll = 10;
          } else {
            _pinsStandingBeforeRoll = standingNow;
            BowlingPhysics.clearKnockedPins(_pins);
          }
          _resetBallForNextRoll();
          _isSettling = false;
          _isRolling = false;
          if (mounted) setState(() {});
          _checkAndTriggerComputerTurn();
        } else {
          // Open frame on roll 2: frame 4 complete
          _nextTurnAfterFrameComplete();
        }
      } else {
        // Roll 3 finished: frame 4 complete
        _nextTurnAfterFrameComplete();
      }
    }
  }

  void _nextTurnAfterFrameComplete() {
    if (_currentPlayerIndex == 0) {
      // Player 1 finished their frame -> Player 2's turn
      _currentPlayerIndex = 1;
      _currentRollInFrame = 1;
      _pins = PinRackGenerator.createInitialRack();
      _pinsStandingBeforeRoll = 10;
      _resetBallForNextRoll();
      _isSettling = false;
      _isRolling = false;
      if (mounted) setState(() {});
      _checkAndTriggerComputerTurn();
    } else {
      // Player 2 finished their frame
      if (_currentFrameIndex < BowlingConfig.totalFrames - 1) {
        // Next frame begins
        _currentFrameIndex++;
        _currentPlayerIndex = 0;
        _currentRollInFrame = 1;
        _pins = PinRackGenerator.createInitialRack();
        _pinsStandingBeforeRoll = 10;
        _resetBallForNextRoll();
        _isSettling = false;
        _isRolling = false;
        if (mounted) setState(() {});
      } else {
        // All 4 frames complete for both players -> MATCH OVER
        _isRolling = false;
        _isSettling = false;
        if (mounted) {
          setState(() {});
          _showGameOverDialog();
        }
      }
    }
  }

  void _resetBallForNextRoll() {
    _ball.reset(startX: _ballStartX);
    _aimAngle = 0.0;
    _spinHook = 0.0;
  }

  void _checkAndTriggerComputerTurn() {
    if (_isComputerTurn && mounted) {
      Future.delayed(const Duration(milliseconds: 800), () {
        if (!mounted || _isRolling) return;
        _executeComputerRoll();
      });
    }
  }

  void _executeComputerRoll() {
    final plan = _ai.planRoll(
      currentPins: _pins,
      isFreshRack: _pinsStandingBeforeRoll == 10,
    );

    _ballStartX = plan.startX;
    _aimAngle = plan.aimAngle;
    _spinHook = plan.spinHook;
    _isAiming = false;

    _launchBall(
      startX: plan.startX,
      aimAngle: plan.aimAngle,
      speed: plan.rollSpeed,
      spinHook: plan.spinHook,
    );
  }

  void _launchBall({
    required double startX,
    required double aimAngle,
    required double speed,
    required double spinHook,
  }) {
    if (_isRolling) return;

    _ball.position = Vector3(startX, BowlingConfig.ballStartZ, 0.0);
    final vx = speed * math.sin(aimAngle);
    final vy = speed * math.cos(aimAngle);
    _ball.velocity = Vector3(vx, vy, 0.0);
    _ball.spinHook = spinHook;
    _ball.isRolling = true;
    _ball.inGutter = false;
    _ball.hasReachedEnd = false;

    _isRolling = true;
    _isSettling = false;
    _isAiming = false;

    HapticFeedback.lightImpact();
    SoundService.instance.playIntensity(
      'bowling_roll',
      (speed / 22.0).clamp(0.0, 1.0),
    );

    if (mounted) setState(() {});
  }

  void _showBanner(String text, Color color) {
    setState(() {
      _statusBanner = text;
      _bannerColor = color;
    });
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted && _statusBanner == text) {
        setState(() => _statusBanner = null);
      }
    });
  }

  void _showGameOverDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => BowlingGameOverDialog(
        players: _players,
        onPlayAgain: () {
          Navigator.of(context).pop();
          _restartMatch();
        },
        onExit: () {
          Navigator.of(context).pop();
          Navigator.of(context).pop();
        },
      ),
    );
  }

  void _restartMatch() {
    setState(() {
      _currentPlayerIndex = 0;
      _currentFrameIndex = 0;
      _currentRollInFrame = 1;
      _pinsStandingBeforeRoll = 10;
      _isRolling = false;
      _isSettling = false;
      _isAiming = false;
      _statusBanner = null;
      for (final p in _players) {
        p.frames.clear();
        p.frames.addAll(
          List.generate(BowlingConfig.totalFrames, (i) => BowlingFrame(frameIndex: i)),
        );
      }
      _pins = PinRackGenerator.createInitialRack();
      _ball.reset();
    });
  }

  // --- Touch Gesture Controls ---
  void _onPanStart(DragStartDetails d) {
    if (_isRolling || _isComputerTurn) return;
    _dragStart = d.localPosition;
    _dragCurrent = d.localPosition;
    _dragStartTime = DateTime.now();
    _isAiming = true;
    setState(() {});
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_isRolling || _isComputerTurn || _dragStart == null) return;
    _dragCurrent = d.localPosition;

    final dx = _dragCurrent!.dx - _dragStart!.dx;
    final dy = _dragCurrent!.dy - _dragStart!.dy;

    // Upward drag is negative dy
    if (dy < -10) {
      // Calculate aim angle from swipe vector
      final rawAngle = math.atan2(dx, -dy);
      _aimAngle = rawAngle.clamp(
        -BowlingConfig.maxAimAngleRadians,
        BowlingConfig.maxAimAngleRadians,
      );

      // Horizontal deviation induces spin hook
      _spinHook = (dx / 80.0).clamp(-1.0, 1.0);
    }
    setState(() {});
  }

  void _onPanEnd(DragEndDetails d) {
    if (_isRolling || _isComputerTurn || _dragStart == null || _dragCurrent == null) {
      _isAiming = false;
      setState(() {});
      return;
    }

    final totalDy = _dragStart!.dy - _dragCurrent!.dy;
    final totalDx = _dragCurrent!.dx - _dragStart!.dx;
    final durationMs = math.max(
      30,
      DateTime.now().difference(_dragStartTime ?? DateTime.now()).inMilliseconds,
    );

    // Check minimum swipe distance
    if (totalDy > BowlingConfig.minSwipeDistance) {
      // Swipe speed in px/s mapped to virtual cm/s
      final swipeSpeedPxPerSec = (totalDy / durationMs) * 1000.0;
      final speedRatio = (swipeSpeedPxPerSec / 2200.0).clamp(0.0, 1.0);
      final speed = BowlingConfig.minRollSpeed +
          speedRatio * (BowlingConfig.maxRollSpeed - BowlingConfig.minRollSpeed);

      final aim = math.atan2(totalDx, totalDy).clamp(
        -BowlingConfig.maxAimAngleRadians,
        BowlingConfig.maxAimAngleRadians,
      );
      final hook = (totalDx / 90.0).clamp(-1.0, 1.0);

      _launchBall(
        startX: _ballStartX,
        aimAngle: aim,
        speed: speed,
        spinHook: hook,
      );
    }

    _dragStart = null;
    _dragCurrent = null;
    _isAiming = false;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final standingCount = BowlingPhysics.countStandingPins(_pins);

    return Scaffold(
      backgroundColor: const Color(0xFF0D111A),
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Scoreboard Header
            _buildScoreboardHeader(),

            // 2. Interactive 3D Bowling Lane Area
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      onPanStart: _onPanStart,
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      child: CustomPaint(
                        painter: BowlingLanePainter(
                          ball: _ball,
                          pins: _pins,
                          isAiming: _isAiming,
                          aimAngle: _aimAngle,
                          spinHook: _spinHook,
                          startX: _ballStartX,
                        ),
                      ),
                    ),
                  ),

                  // Status / Toast Banner Overlay
                  if (_statusBanner != null)
                    Positioned(
                      top: 24,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xEB111827),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _bannerColor, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: _bannerColor.withValues(alpha: 0.35),
                                blurRadius: 16,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Text(
                            _statusBanner!,
                            style: TextStyle(
                              color: _bannerColor,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Bottom Controls Hint / Status Banner
                  Positioned(
                    bottom: 12,
                    left: 16,
                    right: 16,
                    child: _buildBottomStatusBar(standingCount),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreboardHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: const BoxDecoration(
        color: Color(0xFF131826),
        border: Border(bottom: BorderSide(color: Color(0x25FFFFFF), width: 1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Navigation & Match Status Row
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                onPressed: () => Navigator.of(context).pop(),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0x303B82F6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x603B82F6)),
                  ),
                  child: Text(
                    'FRAME ${_currentFrameIndex + 1}/${BowlingConfig.totalFrames} · ROLL $_currentRollInFrame',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF93C5FD),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.help_outline_rounded, color: Colors.white70, size: 20),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => const BowlingRulesDialog(),
                  );
                },
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              IconButton(
                icon: const Icon(Icons.pause_rounded, color: Colors.white70, size: 20),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => BowlingPauseDialog(
                      onResume: () => Navigator.of(context).pop(),
                      onRestart: () {
                        Navigator.of(context).pop();
                        _restartMatch();
                      },
                      onExit: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).pop();
                      },
                    ),
                  );
                },
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(height: 5),
          // Player 1 & Player 2 Scoreboard Rows
          _buildPlayerScoreRow(_players[0], isTurn: _currentPlayerIndex == 0),
          const SizedBox(height: 4),
          _buildPlayerScoreRow(_players[1], isTurn: _currentPlayerIndex == 1),
        ],
      ),
    );
  }

  Widget _buildPlayerScoreRow(BowlingPlayer player, {required bool isTurn}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: isTurn ? const Color(0x253B82F6) : const Color(0x10FFFFFF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isTurn ? const Color(0xFF3B82F6) : const Color(0x15FFFFFF),
          width: isTurn ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          // Player Name & Turn Indicator
          SizedBox(
            width: 62,
            child: Row(
              children: [
                if (isTurn)
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF60A5FA),
                    ),
                  ),
                Expanded(
                  child: Text(
                    player.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isTurn ? Colors.white : Colors.white70,
                      fontSize: 11,
                      fontWeight: isTurn ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 2),
          // 4 Frame Boxes
          Expanded(
            child: Row(
              children: List.generate(BowlingConfig.totalFrames, (fIdx) {
                final frame = player.frames[fIdx];
                final isCurrent = isTurn && fIdx == _currentFrameIndex;
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? const Color(0x353B82F6)
                          : const Color(0x18000000),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: isCurrent
                            ? const Color(0x8060A5FA)
                            : const Color(0x20FFFFFF),
                        width: 0.8,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Rolls mini row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              BowlingScoring.formatRollSymbol(
                                frame.roll1,
                                isFirstRoll: true,
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 1.5),
                            Text(
                              BowlingScoring.formatRollSymbol(
                                frame.roll2,
                                previousRoll: frame.roll1,
                                isFirstRoll: false,
                              ),
                              style: const TextStyle(
                                color: Color(0xFF93C5FD),
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (fIdx == BowlingConfig.totalFrames - 1) ...[
                              const SizedBox(width: 1.5),
                              Text(
                                BowlingScoring.formatRollSymbol(
                                  frame.roll3,
                                  previousRoll: frame.roll2,
                                  isFirstRoll: false,
                                ),
                                style: const TextStyle(
                                  color: Color(0xFFFBBF24),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ],
                        ),
                        // Cumulative total in frame
                        Text(
                          frame.cumulativeScore?.toString() ?? '',
                          style: const TextStyle(
                            color: Color(0xFFFBBF24),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(width: 4),
          // Total Score
          Container(
            width: 28,
            alignment: Alignment.centerRight,
            child: Text(
              player.totalScore.toString(),
              style: TextStyle(
                color: isTurn ? const Color(0xFFFBBF24) : Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomStatusBar(int standingPins) {
    if (_isComputerTurn) {
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xCC111827),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x403B82F6)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(Color(0xFF60A5FA)),
                ),
              ),
              SizedBox(width: 10),
              Text(
                'Computer is lining up shot...',
                style: TextStyle(
                  color: Color(0xFF93C5FD),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Pins remaining pill
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xCC0F172A),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x30FFFFFF)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🎳', style: TextStyle(fontSize: 13)),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    '$standingPins Pins Standing',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Swipe instruction hint
        if (!_isRolling)
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xCC1E3A8A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0x6060A5FA)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swipe_up_rounded, color: Color(0xFF93C5FD), size: 14),
                  SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Swipe to roll',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
