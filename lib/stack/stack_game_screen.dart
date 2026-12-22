import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/sound_service.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'stack_logic.dart';
import 'stack_painter.dart';

/// Crane Tower Rush (id: 'stack'): release shipping containers from an
/// overhead industrial tower crane to build a sky-high tower.
class StackGameScreen extends StatefulWidget {
  final StackGame? game;
  const StackGameScreen({super.key, this.game});

  @override
  State<StackGameScreen> createState() => _StackGameScreenState();
}

class _StackGameScreenState extends State<StackGameScreen>
    with SingleTickerProviderStateMixin {
  static const _kBestKey = 'stack_best_score';
  late final StackGame _game = widget.game ?? StackGame();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  late bool _hasStarted = widget.game != null;
  String? _callout;
  bool _calloutPerfect = false;
  int _calloutId = 0;

  @override
  void initState() {
    super.initState();
    SoundService.instance.preloadGame('stack');
    _loadBest();
    _ticker = createTicker((elapsed) {
      if (_lastTick == Duration.zero) {
        _lastTick = elapsed;
        return;
      }
      final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
      _lastTick = elapsed;
      if (!mounted) return;
      if (!_hasStarted) {
        // Gently patrol the crane on the start screen for visual life.
        setState(() {
          _game.step(dt * 0.55);
        });
        return;
      }
      setState(() {
        _game.step(dt);
      });
    })..start();
  }

  Future<void> _loadBest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_kBestKey) ?? 0;
      if (!mounted) return;
      if (saved > _game.bestScore) {
        setState(() => _game.bestScore = saved);
      }
    } catch (_) {
      // Ignore storage errors in tests / restricted environments.
    }
  }

  Future<void> _saveBest(int best) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kBestKey, best);
    } catch (_) {
      // Ignore storage errors.
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    SoundService.instance.stopAll();
    super.dispose();
  }

  void _startBuilding() {
    HapticFeedback.mediumImpact();
    SoundService.instance.play('stack_start');
    setState(() {
      _game.restart();
      _hasStarted = true;
      _callout = null;
    });
  }

  void _onTap() {
    if (!_hasStarted || _game.isOver || _game.isPaused) return;
    final outcome = _game.drop();
    if (outcome == StackDropOutcome.perfect) {
      HapticFeedback.mediumImpact();
      SoundService.instance.playEscalating('stack_perfect', _game.perfectStreak, 6);
    } else if (outcome == StackDropOutcome.placed) {
      HapticFeedback.selectionClick();
      SoundService.instance.playVariant('stack_thunk', 4);
      if (_game.score % 4 == 0) {
        SoundService.instance.playVariant('stack_creak', 2, volume: 0.55);
      }
    } else {
      HapticFeedback.heavyImpact();
      SoundService.instance.play('stack_collapse');
    }
    if (_game.bestScore > 0) {
      _saveBest(_game.bestScore);
    }
    setState(() {
      _calloutId++;
      if (outcome == StackDropOutcome.perfect) {
        _calloutPerfect = true;
        _callout = _game.perfectStreak > 1
            ? 'PERFECT x${_game.perfectStreak} (+${1 + _game.lastDropBonus})'
            : 'PERFECT DROP!';
      } else if (outcome == StackDropOutcome.placed) {
        _calloutPerfect = false;
        _callout = 'LOCKED IN!';
      } else {
        _calloutPerfect = false;
        _callout = null;
      }
    });
  }

  void _restart() {
    HapticFeedback.lightImpact();
    SoundService.instance.play('stack_start');
    setState(() {
      _game.restart();
      _hasStarted = true;
      _callout = null;
    });
  }

  void _togglePause() {
    if (!_hasStarted || _game.isOver) return;
    HapticFeedback.selectionClick();
    setState(() {
      _game.togglePause();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.backgroundBottom,
      body: SizedBox.expand(
        child: Stack(
          fit: StackFit.expand,
          children: [
          // Full-screen construction-site canvas & tap target
          Positioned.fill(
            child: GestureDetector(
              key: const Key('stack_tap_area'),
              behavior: HitTestBehavior.opaque,
              onTap: _onTap,
              child: CustomPaint(
                painter: StackCartoonPainter(game: _game),
                size: Size.infinite,
              ),
            ),
          ),

          // Live Gameplay HUD
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const AppBackButton(),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'CRANE TOWER RUSH',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.subheading.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                shadows: const [
                                  Shadow(color: Colors.black54, blurRadius: 6),
                                ],
                              ),
                            ),
                            Text(
                              'Floor ${_game.containersPlaced}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w600,
                                shadows: const [
                                  Shadow(color: Colors.black54, blurRadius: 4),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_hasStarted && !_game.isOver)
                        IconButton(
                          key: const Key('stack_pause'),
                          onPressed: _togglePause,
                          tooltip: _game.isPaused ? 'Resume' : 'Pause',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(alpha: 0.35),
                          ),
                          icon: Icon(
                            _game.isPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            color: Colors.white,
                          ),
                        ),
                      const SizedBox(width: 4),
                      IconButton(
                        key: const Key('stack_restart'),
                        onPressed: _restart,
                        tooltip: 'Restart',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.35),
                        ),
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: _HudPill(
                          label: 'SCORE',
                          valueKey: const Key('stack_score'),
                          value: '${_game.score}',
                          accent: const Color(0xFFFBBF24),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: _HudPill(
                          label: 'BEST',
                          valueKey: const Key('stack_best'),
                          value: '${_game.bestScore}',
                          accent: const Color(0xFF38BDF8),
                        ),
                      ),
                    ],
                  ),
                  if (_hasStarted && _callout != null && !_game.isOver)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Container(
                          key: ValueKey(_calloutId),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _calloutPerfect
                                ? const Color(0xFFF59E0B).withValues(alpha: 0.92)
                                : Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _calloutPerfect
                                  ? Colors.white.withValues(alpha: 0.7)
                                  : Colors.white24,
                            ),
                          ),
                          child: Text(
                            _callout!,
                            style: AppTextStyles.caption.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Start Screen Overlay (shown on normal launch until Start is tapped)
          if (!_hasStarted)
            Positioned.fill(
              child: _StartOverlay(
                bestScore: _game.bestScore,
                onStart: _startBuilding,
              ),
            ),

          // Pause Overlay
          if (_hasStarted && _game.isPaused && !_game.isOver)
            Positioned.fill(
              child: _PauseOverlay(
                score: _game.score,
                floor: _game.containersPlaced,
                onResume: _togglePause,
                onRestart: _restart,
                onExit: () => Navigator.of(context).maybePop(),
              ),
            ),

          // Game Over Overlay (shown after progressive collapse animation settles)
          if (_hasStarted &&
              _game.isOver &&
              (_game.collapsedSections.isEmpty || _game.collapseTimer >= 0.95))
            Positioned.fill(
              child: _GameOverOverlay(
                score: _game.score,
                bestScore: _game.bestScore,
                floors: _game.containersPlaced,
                comboBonus: _game.comboBonus,
                onPlayAgain: _restart,
                onExit: () => Navigator.of(context).maybePop(),
              ),
            ),
        ],
      ),
      ),
    );
  }
}

class _HudPill extends StatelessWidget {
  final String label;
  final Key valueKey;
  final String value;
  final Color accent;

  const _HudPill({
    required this.label,
    required this.valueKey,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: Colors.white70,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            key: valueKey,
            style: AppTextStyles.subheading.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _StartOverlay extends StatelessWidget {
  final int bestScore;
  final VoidCallback onStart;

  const _StartOverlay({
    required this.bestScore,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.56),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 328),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppPalette.backgroundElevated.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.6),
                    width: 1.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 24,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        'CONSTRUCTION ARCADE',
                        style: AppTextStyles.caption.copyWith(
                          color: const Color(0xFFFBBF24),
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Icon(
                      Icons.precision_manufacturing_rounded,
                      size: 34,
                      color: Color(0xFFFBBF24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'CRANE TOWER RUSH',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.heading.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tap to drop each container from the crane hook. Align cleanly for combos!',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    if (bestScore > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Best Score: $bestScore',
                        style: AppTextStyles.subheading.copyWith(
                          color: const Color(0xFF38BDF8),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    AppButton(
                      key: const Key('stack_start_button'),
                      text: 'Start Building',
                      height: 46,
                      icon: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                      onPressed: onStart,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  final int score;
  final int floor;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onExit;

  const _PauseOverlay({
    required this.score,
    required this.floor,
    required this.onResume,
    required this.onRestart,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.62),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppPalette.backgroundElevated,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'CRANE PAUSED',
                    style: AppTextStyles.title.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Score $score  •  Floor $floor',
                    style: AppTextStyles.body.copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: 18),
                  AppButton(
                    key: const Key('stack_resume'),
                    text: 'Resume',
                    icon: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                    onPressed: onResume,
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    text: 'Restart',
                    variant: AppButtonVariant.secondary,
                    onPressed: onRestart,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('stack_exit'),
                    onPressed: onExit,
                    child: const Text(
                      'Exit to Arcade',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameOverOverlay extends StatelessWidget {
  final int score;
  final int bestScore;
  final int floors;
  final int comboBonus;
  final VoidCallback onPlayAgain;
  final VoidCallback onExit;

  const _GameOverOverlay({
    required this.score,
    required this.bestScore,
    required this.floors,
    required this.comboBonus,
    required this.onPlayAgain,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final isNewBest = score > 0 && score >= bestScore;
    return Container(
      color: Colors.black.withValues(alpha: 0.64),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppPalette.backgroundElevated,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isNewBest
                      ? const Color(0xFFFBBF24).withValues(alpha: 0.7)
                      : Colors.white24,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    isNewBest
                        ? 'assets/games/objects/custom_3d/crown_gold.png'
                        : 'assets/games/objects/custom_3d/trophy_gold.png',
                    width: 64,
                    height: 64,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isNewBest ? 'NEW RECORD!' : 'SHIFT COMPLETE',
                    style: AppTextStyles.heading.copyWith(
                      color: isNewBest ? const Color(0xFFFBBF24) : Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$score',
                    style: AppTextStyles.title.copyWith(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'TOTAL SCORE',
                    style: AppTextStyles.caption.copyWith(
                      color: Colors.white60,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _StatChip(label: 'Best', value: '$bestScore'),
                      _StatChip(label: 'Floors', value: '$floors'),
                      _StatChip(label: 'Combo +', value: '$comboBonus'),
                    ],
                  ),
                  const SizedBox(height: 18),
                  AppButton(
                    key: const Key('stack_play_again'),
                    text: 'Play Again',
                    icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                    onPressed: onPlayAgain,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: onExit,
                    child: const Text(
                      'Exit to Arcade',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;

  const _StatChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: AppTextStyles.subheading.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(color: Colors.white60),
          ),
        ],
      ),
    );
  }
}
