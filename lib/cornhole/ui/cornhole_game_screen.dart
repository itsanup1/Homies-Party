import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../../services/sound_service.dart';
import '../../ui/app_button.dart';
import '../../ui/app_palette.dart';
import '../../ui/app_text_styles.dart';
import '../ai/cornhole_ai.dart';
import '../cornhole_config.dart';
import '../models/cornhole_models.dart';
import '../physics/cornhole_physics.dart';
import '../rendering/cornhole_board_painter.dart';
import 'cornhole_dialogs.dart';

/// Interactive Cornhole game screen supporting local 2-Player Pass & Play
/// and 1-Player vs Computer AI with instinct flick controls and upgraded scene design.
class CornholeGameScreen extends StatefulWidget {
  final CornholeGameMode mode;
  final CornholeMatchState? initialMatchState;

  const CornholeGameScreen({
    super.key,
    this.mode = CornholeGameMode.passAndPlay,
    this.initialMatchState,
  });

  @override
  State<CornholeGameScreen> createState() => _CornholeGameScreenState();
}

class _CornholeGameScreenState extends State<CornholeGameScreen>
    with SingleTickerProviderStateMixin {
  late CornholeMatchState _matchState;
  late final CornholeAi _ai;
  Ticker? _ticker;
  Duration _lastTickTime = Duration.zero;

  // Touch gesture throwing state (Instinct flick)
  Offset? _dragStart;
  Offset? _dragCurrent;
  Offset? _dragVector;
  bool _isAiming = false;

  // Banner feedback toast
  String? _bannerText;
  Color _bannerColor = AppPalette.confetti;
  Timer? _bannerTimer;

  // Round end summary sheet visibility
  RoundResult? _completedRoundResult;
  bool _showingRoundSummary = false;

  // AI turn automation
  bool _aiIsThinking = false;
  Timer? _aiTimer;

  @override
  void initState() {
    super.initState();
    SoundService.instance.preloadGame('cornhole');
    SoundService.instance.play('cornhole_start');
    _ai = CornholeAi();
    _initMatch();
  }

  void _initMatch() {
    _matchState = widget.initialMatchState ??
        CornholeMatchState.initial(
          mode: widget.mode,
          initialWind: _generateWind(),
        );
    _showingRoundSummary = false;
    _completedRoundResult = null;
    _startTicker();
  }

  double _generateWind() {
    final rng = math.Random();
    return (rng.nextDouble() * 2.0 - 1.0) * CornholeConfig.maxWindSpeed * 0.75;
  }

  void _startTicker() {
    _ticker?.dispose();
    _lastTickTime = Duration.zero;
    _ticker = createTicker(_onTick)..start();
  }

  void _stopTicker() {
    _ticker?.stop();
  }

  @override
  void dispose() {
    _stopTicker();
    _ticker?.dispose();
    _bannerTimer?.cancel();
    _aiTimer?.cancel();
    SoundService.instance.stopAll();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_lastTickTime == Duration.zero) {
      _lastTickTime = elapsed;
      return;
    }

    final double dt = (elapsed - _lastTickTime).inMicroseconds / 1000000.0;
    _lastTickTime = elapsed;

    final safeDt = dt.clamp(0.001, 0.033);

    // Run physics simulation with fixed sub-steps
    final events = CornholePhysics.stepWithSubSteps(
      bags: _matchState.activeBags,
      dt: safeDt,
      windSpeedX: _matchState.windSpeedX,
      subSteps: 2,
    );

    for (final event in events) {
      _handlePhysicsEvent(event);
    }

    // Check if all bags have settled
    if (!_matchState.isRoundComplete &&
        CornholePhysics.areAllBagsSettled(_matchState.activeBags)) {
      final totalBagsRemaining =
          _matchState.redBagsRemaining + _matchState.blueBagsRemaining;

      if (totalBagsRemaining == 0 &&
          _matchState.activeBags.length == CornholeConfig.totalBagsPerRound) {
        _finishRound();
      } else if (_matchState.mode == CornholeGameMode.vsComputer &&
          _matchState.activePlayer == CornholePlayer.blue &&
          !_aiIsThinking &&
          !_showingRoundSummary) {
        _triggerAiTurn();
      }
    }

    setState(() {});
  }

  void _handlePhysicsEvent(CornholePhysicsEvent event) {
    switch (event) {
      case CornholePhysicsEvent.airmailSink:
        HapticFeedback.heavyImpact();
        SoundService.instance.play('cornhole_hole');
        _showBanner('Airmail! ✈️ +3', AppPalette.confetti);
        break;
      case CornholePhysicsEvent.holeSink:
        HapticFeedback.heavyImpact();
        SoundService.instance.play('cornhole_hole');
        _showBanner('Hole! 🎯 +3', AppPalette.confetti);
        break;
      case CornholePhysicsEvent.boardImpact:
        HapticFeedback.lightImpact();
        SoundService.instance.playVariant('cornhole_thud', 4);
        _showBanner('On the board! 🪵 +1', AppPalette.sky);
        break;
      case CornholePhysicsEvent.grassLanding:
        HapticFeedback.lightImpact();
        SoundService.instance.playVariant('cornhole_thud', 4, volume: 0.65);
        _showBanner('Off the board 🌱', AppPalette.cream);
        break;
      case CornholePhysicsEvent.bagCollision:
        HapticFeedback.mediumImpact();
        SoundService.instance.playVariant('cornhole_bump', 2);
        _showBanner('Bag Bump! 💥', AppPalette.sky);
        break;
      case CornholePhysicsEvent.bagKnockedOff:
        HapticFeedback.heavyImpact();
        SoundService.instance.play('cornhole_slide');
        _showBanner('Knocked off! ❌', AppPalette.candy);
        break;
    }
  }

  void _showBanner(String text, Color color) {
    _bannerTimer?.cancel();
    _bannerText = text;
    _bannerColor = color;
    _bannerTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() => _bannerText = null);
      }
    });
  }

  void _handlePanStart(DragStartDetails details) {
    if (_showingRoundSummary || _matchState.isMatchOver) return;
    if (_matchState.mode == CornholeGameMode.vsComputer &&
        _matchState.activePlayer == CornholePlayer.blue) {
      return; // Computer's turn
    }
    if (!CornholePhysics.areAllBagsSettled(_matchState.activeBags)) {
      return; // Still moving
    }

    _dragStart = details.localPosition;
    _dragCurrent = details.localPosition;
    _dragVector = null;
    _isAiming = true;
    HapticFeedback.selectionClick();
    setState(() {});
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (!_isAiming || _dragStart == null) return;
    _dragCurrent = details.localPosition;
    final delta = _dragCurrent! - _dragStart!;

    // Flick vector: if swiped forward (dy < 0), direct forward flick.
    // If pulled back (dy > 0), invert Y so slingshot pull also intuitively directs toward board.
    if (delta.dy < 0) {
      _dragVector = delta;
    } else {
      _dragVector = Offset(delta.dx, -delta.dy);
    }

    setState(() {});
  }

  void _handlePanEnd(DragEndDetails details) {
    if (!_isAiming || _dragStart == null || _dragCurrent == null) {
      _resetDrag();
      return;
    }

    final rawDelta = _dragCurrent! - _dragStart!;
    _resetDrag();

    Offset swipeVector;
    if (rawDelta.dy < 0) {
      swipeVector = rawDelta;
    } else {
      swipeVector = Offset(rawDelta.dx, -rawDelta.dy);
    }

    final dist = swipeVector.distance;
    if (dist < CornholeConfig.minDragDistance) {
      return;
    }

    _executeFlick(swipeVector, details.velocity.pixelsPerSecond);
  }

  void _resetDrag() {
    _isAiming = false;
    _dragStart = null;
    _dragCurrent = null;
    _dragVector = null;
    setState(() {});
  }

  void _executeFlick(Offset swipeVector, Offset flingVelocity) {
    final dist = swipeVector.distance.clamp(
      CornholeConfig.minDragDistance,
      CornholeConfig.maxDragDistance,
    );
    final distFraction = (dist - CornholeConfig.minDragDistance) /
        (CornholeConfig.maxDragDistance - CornholeConfig.minDragDistance);

    // Power combining swipe length and flick speed
    final flingSpeed = flingVelocity.distance;
    final flingFraction = (flingSpeed / 1800.0).clamp(0.0, 1.0);
    final powerFraction =
        (distFraction * 0.65 + flingFraction * 0.35).clamp(0.15, 1.0);

    final launchSpeed = CornholeConfig.minLaunchSpeed +
        powerFraction *
            (CornholeConfig.maxLaunchSpeed - CornholeConfig.minLaunchSpeed);

    // Aim yaw based on swipe lateral direction
    final aimYaw = (swipeVector.dx / 85.0).clamp(-0.35, 0.35);
    const pitch = CornholeConfig.basePitchAngle;

    // Small natural instinct randomness (~0.8 deg, ~1.5% speed)
    final rng = math.Random();
    final angleVariance =
        (rng.nextDouble() * 2.0 - 1.0) * CornholeConfig.randomAngleVarianceMax;
    final powerVariance = 1.0 +
        (rng.nextDouble() * 2.0 - 1.0) * CornholeConfig.randomPowerVarianceMax;

    final actualSpeed = launchSpeed * powerVariance;
    final actualYaw = aimYaw + angleVariance;

    final vx = actualSpeed * math.sin(actualYaw);
    final vy = actualSpeed * math.cos(pitch);
    final vz = actualSpeed * math.sin(pitch);

    _launchBag(Vector3(vx, vy, vz));
  }

  void _launchBag(Vector3 launchVelocity) {
    HapticFeedback.mediumImpact();
    SoundService.instance.playIntensity(
      'cornhole_whoosh',
      (launchVelocity.length / 18.0).clamp(0.0, 1.0),
    );

    final player = _matchState.activePlayer;
    final bagId = _matchState.activeBags.length + 1;

    final bag = CornholeBag(
      id: bagId,
      owner: player,
      position: const Vector3(
        0,
        -CornholeConfig.throwDistance,
        CornholeConfig.releaseHeight,
      ),
      velocity: launchVelocity,
      status: BagStatus.flying,
      rotation: 0.0,
      angularVelocity: (math.Random().nextDouble() * 2.0 - 1.0) * 3.5,
      isAirmail: true,
    );

    final updatedBags = List<CornholeBag>.from(_matchState.activeBags)..add(bag);
    final newRedRemaining = player == CornholePlayer.red
        ? _matchState.redBagsRemaining - 1
        : _matchState.redBagsRemaining;
    final newBlueRemaining = player == CornholePlayer.blue
        ? _matchState.blueBagsRemaining - 1
        : _matchState.blueBagsRemaining;

    final nextPlayer = player.opponent;

    _matchState = _matchState.copyWith(
      activeBags: updatedBags,
      redBagsRemaining: newRedRemaining,
      blueBagsRemaining: newBlueRemaining,
      activePlayer: nextPlayer,
      announcement: '${nextPlayer.displayName}\'s throw',
    );

    setState(() {});
  }

  void _triggerAiTurn() {
    _aiIsThinking = true;
    _aiTimer?.cancel();
    _aiTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _showingRoundSummary || _matchState.isMatchOver) {
        _aiIsThinking = false;
        return;
      }

      final plan = _ai.computeThrow(
        matchState: _matchState,
        aiPlayer: CornholePlayer.blue,
      );

      // Show small direction arrow near the bag for the AI flick
      setState(() {
        _isAiming = true;
        _dragVector = plan.simulatedDragOffset;
      });

      // Release flick after quick aim pause
      _aiTimer = Timer(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        _resetDrag();
        _launchBag(plan.launchVelocity);
        _aiIsThinking = false;
      });
    });
  }

  void _finishRound() {
    final result = RoundResult.calculate(
      roundNumber: _matchState.currentRound,
      bags: _matchState.activeBags,
    );

    final newRedScore = _matchState.redTotalScore + result.redNetScore;
    final newBlueScore = _matchState.blueTotalScore + result.blueNetScore;

    final history = List<RoundResult>.from(_matchState.roundHistory)..add(result);

    bool matchOver = false;
    CornholePlayer? matchWinner;

    if (newRedScore >= CornholeConfig.targetWinScore ||
        newBlueScore >= CornholeConfig.targetWinScore) {
      matchOver = true;
      if (newRedScore > newBlueScore) {
        matchWinner = CornholePlayer.red;
      } else if (newBlueScore > newRedScore) {
        matchWinner = CornholePlayer.blue;
      } else {
        matchWinner = null;
      }
    } else if (_matchState.currentRound >= CornholeConfig.maxRounds) {
      matchOver = true;
      if (newRedScore > newBlueScore) {
        matchWinner = CornholePlayer.red;
      } else if (newBlueScore > newRedScore) {
        matchWinner = CornholePlayer.blue;
      } else {
        matchWinner = null;
      }
    }

    _matchState = _matchState.copyWith(
      redTotalScore: newRedScore,
      blueTotalScore: newBlueScore,
      isRoundComplete: true,
      isMatchOver: matchOver,
      matchWinner: matchWinner,
      roundHistory: history,
    );

    _completedRoundResult = result;
    _showingRoundSummary = true;
    HapticFeedback.heavyImpact();

    if (matchOver) {
      _showGameOverDialog();
    }
  }

  void _advanceToNextRound() {
    if (_matchState.isMatchOver) return;

    final nextRoundStarter =
        _completedRoundResult?.roundWinner ?? _matchState.activePlayer;

    _matchState = _matchState.copyWith(
      currentRound: _matchState.currentRound + 1,
      activePlayer: nextRoundStarter,
      activeBags: [],
      redBagsRemaining: CornholeConfig.bagsPerPlayerPerRound,
      blueBagsRemaining: CornholeConfig.bagsPerPlayerPerRound,
      isRoundComplete: false,
      windSpeedX: _generateWind(),
      announcement:
          'Round ${_matchState.currentRound + 1} - ${nextRoundStarter.displayName} throws first!',
    );

    _showingRoundSummary = false;
    _completedRoundResult = null;
    setState(() {});

    if (_matchState.mode == CornholeGameMode.vsComputer &&
        _matchState.activePlayer == CornholePlayer.blue) {
      _triggerAiTurn();
    }
  }

  void _showGameOverDialog() {
    CornholeDialogs.showGameOver(
      context: context,
      matchState: _matchState,
      onPlayAgain: () {
        setState(() {
          _initMatch();
        });
      },
      onQuit: () {
        Navigator.of(context).maybePop();
      },
    );
  }

  void _onPausePressed() async {
    final result = await CornholeDialogs.showPause(context);
    if (!mounted) return;
    if (result == 'restart') {
      setState(() => _initMatch());
    } else if (result == 'quit') {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppPalette.backgroundGradient,
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // 1. 3D Cornhole Court Interactive Canvas (Board in upper view, throwing area in lower view)
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('cornhole_canvas'),
                  behavior: HitTestBehavior.opaque,
                  onPanStart: _handlePanStart,
                  onPanUpdate: _handlePanUpdate,
                  onPanEnd: _handlePanEnd,
                  child: CustomPaint(
                    painter: CornholeBoardPainter(
                      matchState: _matchState,
                      dragVector: _dragVector,
                      isAiming: _isAiming,
                      activePlayer: _matchState.activePlayer,
                    ),
                  ),
                ),
              ),

              // 2. Full-Width Upgraded Top Scoreboard with integrated buttons
              Positioned(
                top: 8,
                left: 12,
                right: 12,
                child: _buildUpgradedScoreboard(),
              ),

              // 3. Floating Banner Toast Announcement
              if (_bannerText != null)
                Positioned(
                  top: 155,
                  left: 20,
                  right: 20,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: _bannerColor,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppPalette.ink, width: 2.0),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Text(
                        _bannerText!,
                        style: AppTextStyles.heading.copyWith(
                          color: AppPalette.ink,
                          fontSize: 17,
                        ),
                      ),
                    ),
                  ),
                ),

              // 4. Subtle Bottom Instruction Bar
              Positioned(
                bottom: 10,
                left: 16,
                right: 16,
                child: _buildBottomInstructionBar(),
              ),

              // 5. Round Summary Modal Overlay
              if (_showingRoundSummary && _completedRoundResult != null)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.65),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Center(
                      child: _buildRoundSummaryCard(_completedRoundResult!),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUpgradedScoreboard() {
    final isRedTurn = _matchState.activePlayer == CornholePlayer.red;
    final isBlueTurn = _matchState.activePlayer == CornholePlayer.blue;

    final windSpeed = _matchState.windSpeedX.abs();
    final windDirection = _matchState.windSpeedX > 0.5
        ? 'E ➡️'
        : _matchState.windSpeedX < -0.5
            ? '⬅️ W'
            : 'Calm';

    return Container(
      key: const Key('cornhole_scoreboard'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: AppPalette.panel.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppPalette.glassBorder, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Row: Exit button, Round badge, Wind, Rules & Pause icons
          Row(
            children: [
              // Small Exit Button
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('cornhole_back_button'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppPalette.glassSurface,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppPalette.glassBorder),
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppPalette.cream,
                      size: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Round info badge
              Expanded(
                child: Center(
                  child: Text(
                    'ROUND ${_matchState.currentRound}/${CornholeConfig.maxRounds} • FIRST TO 21',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppPalette.confetti,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // Wind pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: AppPalette.backgroundElevated,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('💨', style: TextStyle(fontSize: 9)),
                    const SizedBox(width: 2),
                    Text(
                      windSpeed < 0.5 ? 'Calm' : '${windSpeed.toStringAsFixed(1)} $windDirection',
                      style: AppTextStyles.caption.copyWith(
                        color: AppPalette.cream,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),

              // Rules Icon
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('cornhole_rules_button'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => CornholeDialogs.showRules(context),
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppPalette.glassSurface,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppPalette.glassBorder),
                    ),
                    child: const Icon(
                      Icons.help_outline_rounded,
                      color: AppPalette.confetti,
                      size: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Pause Icon
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('cornhole_pause_button'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: _onPausePressed,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppPalette.glassSurface,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppPalette.glassBorder),
                    ),
                    child: const Icon(
                      Icons.pause_rounded,
                      color: AppPalette.cream,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Main Score Row: Player 1 (Red) vs Player 2 / CPU (Blue)
          Row(
            children: [
              // Player 1 (Red)
              Expanded(
                child: _buildPlayerCard(
                  player: CornholePlayer.red,
                  name: 'Player 1',
                  score: _matchState.redTotalScore,
                  bagsRemaining: _matchState.redBagsRemaining,
                  isActive: isRedTurn,
                ),
              ),

              // Center VS & Live Round Difference Pill
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  children: [
                    Text(
                      'VS',
                      style: AppTextStyles.caption.copyWith(
                        color: AppPalette.cream.withValues(alpha: 0.5),
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    _buildLiveRoundScorePill(),
                  ],
                ),
              ),

              // Player 2 / CPU (Blue)
              Expanded(
                child: _buildPlayerCard(
                  player: CornholePlayer.blue,
                  name: _matchState.mode == CornholeGameMode.vsComputer ? 'Computer' : 'Player 2',
                  score: _matchState.blueTotalScore,
                  bagsRemaining: _matchState.blueBagsRemaining,
                  isActive: isBlueTurn,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerCard({
    required CornholePlayer player,
    required String name,
    required int score,
    required int bagsRemaining,
    required bool isActive,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isActive
            ? player.color.withValues(alpha: 0.20)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: isActive
            ? Border.all(color: player.lightColor, width: 1.5)
            : Border.all(color: Colors.transparent, width: 1.5),
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: player.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyBold.copyWith(
                    color: player.lightColor,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          Text(
            '$score',
            style: AppTextStyles.title.copyWith(fontSize: 26, height: 1.1),
          ),
          const SizedBox(height: 3),
          // 4 bag indicator dots
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(CornholeConfig.bagsPerPlayerPerRound, (index) {
              final isAvailable = index < bagsRemaining;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: isAvailable
                      ? player.color
                      : player.color.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isAvailable ? Colors.white : Colors.white24,
                    width: 0.7,
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveRoundScorePill() {
    int redRaw = 0;
    int blueRaw = 0;
    for (final bag in _matchState.activeBags) {
      if (bag.owner == CornholePlayer.red) {
        redRaw += bag.scoreValue;
      } else {
        blueRaw += bag.scoreValue;
      }
    }

    String text;
    Color color;
    if (redRaw > blueRaw) {
      text = '+${redRaw - blueRaw} Red';
      color = CornholePlayer.red.lightColor;
    } else if (blueRaw > redRaw) {
      text = '+${blueRaw - redRaw} Blue';
      color = CornholePlayer.blue.lightColor;
    } else {
      text = 'Tied';
      color = AppPalette.cream.withValues(alpha: 0.7);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppPalette.backgroundElevated,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildBottomInstructionBar() {
    final isComputerTurn = _matchState.mode == CornholeGameMode.vsComputer &&
        _matchState.activePlayer == CornholePlayer.blue;

    final String instruction;
    if (_showingRoundSummary) {
      instruction = 'Round complete!';
    } else if (isComputerTurn) {
      instruction = '🤖 Computer is aiming...';
    } else if (_isAiming) {
      instruction = '🎯 Flick toward the board to toss!';
    } else {
      instruction = '${_matchState.activePlayer.displayName} - Touch the bag & flick toward the board';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppPalette.panel.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.glassBorder),
      ),
      child: Center(
        child: Text(
          instruction,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.caption.copyWith(
            color: AppPalette.cream,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildRoundSummaryCard(RoundResult result) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppPalette.backgroundElevated,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppPalette.confetti, width: 2.0),
        boxShadow: const [
          BoxShadow(
            color: Colors.black87,
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Round ${result.roundNumber} Result',
            style: AppTextStyles.title.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Column(
                children: [
                  Text(
                    'Red',
                    style: AppTextStyles.bodyBold.copyWith(
                      color: CornholePlayer.red.lightColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${result.redRawScore} pts',
                    style: AppTextStyles.heading.copyWith(fontSize: 20),
                  ),
                ],
              ),
              const Text('vs', style: AppTextStyles.subheading),
              Column(
                children: [
                  Text(
                    _matchState.mode == CornholeGameMode.vsComputer ? 'Computer' : 'Blue',
                    style: AppTextStyles.bodyBold.copyWith(
                      color: CornholePlayer.blue.lightColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${result.blueRawScore} pts',
                    style: AppTextStyles.heading.copyWith(fontSize: 20),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppPalette.panel,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              result.summary,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyBold.copyWith(
                color: AppPalette.confetti,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 18),
          AppButton(
            key: const Key('cornhole_next_round_button'),
            text: _matchState.isMatchOver ? 'View Results' : 'Next Round ➡️',
            width: double.infinity,
            height: 48,
            onPressed: () {
              if (_matchState.isMatchOver) {
                _showGameOverDialog();
              } else {
                _advanceToNextRound();
              }
            },
          ),
        ],
      ),
    );
  }
}
