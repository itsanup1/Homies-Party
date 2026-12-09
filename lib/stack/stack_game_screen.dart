import 'dart:math' as math;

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
    super.dispose();
  }

  void _startBuilding() {
    HapticFeedback.mediumImpact();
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
      SoundService.instance.playPerfect();
    } else if (outcome == StackDropOutcome.placed) {
      HapticFeedback.selectionClick();
      SoundService.instance.playDrop();
    } else {
      HapticFeedback.heavyImpact();
      SoundService.instance.playMiss();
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
                painter: _CraneTowerPainter(_game),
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

          // Game Over Overlay
          if (_hasStarted && _game.isOver)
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

class _CraneTowerPainter extends CustomPainter {
  final StackGame game;

  _CraneTowerPainter(this.game);

  static const _containerColors = <Color>[
    Color(0xFF475569), // Foundation concrete steel
    Color(0xFFEA580C), // Cargo Orange
    Color(0xFF0284C7), // Maersk Blue
    Color(0xFF059669), // Emerald Logistics
    Color(0xFFDC2626), // Crimson Freight
    Color(0xFFD97706), // Amber Gold
    Color(0xFF7C3AED), // Violet Express
    Color(0xFF0D9488), // Teal Harbor
  ];

  Color _colorFor(int idx) => _containerColors[idx % _containerColors.length];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final blockHeight = (h * 0.044).clamp(22.0, 34.0);
    final baseY = h * 0.86;

    // Camera scrolls upward smoothly as the tower grows taller.
    final visibleCapacity = ((baseY - h * 0.34) / blockHeight).floor();
    final scrollLevels = math.max(0, game.tower.length - visibleCapacity);
    final scrollPx = scrollLevels * blockHeight;

    _paintSkyAndBackdrop(canvas, size, scrollPx);

    // Draw construction ground pad when still near ground level.
    final groundY = baseY + scrollPx;
    if (groundY < h + 80) {
      _paintGroundSite(canvas, w, h, groundY);
    }

    // Draw placed shipping containers with subtle tower wobble on upper blocks.
    final total = game.tower.length;
    for (var i = 0; i < total; i++) {
      final b = game.tower[i];
      final landedY = baseY - (i + 1) * blockHeight + scrollPx;
      if (landedY > h + 40 || landedY + blockHeight < -40) continue;

      final wobbleFactor = total <= 1 ? 0.0 : (i / total);
      final wobblePx = game.currentWobble * w * wobbleFactor;

      // Animate the latest container dropping down from the crane hook.
      var drawY = landedY;
      var drawLeft = b.left * w + wobblePx;
      if (i == total - 1 && i > 0 && game.dropAnimProgress < 1.0) {
        final craneHookY = h * 0.25;
        final t = Curves.easeInQuad.transform(game.dropAnimProgress);
        drawY = craneHookY + (landedY - craneHookY) * t;
        drawLeft = (game.dropFromLeft * w) * (1 - t) + drawLeft * t;
      }

      _paintContainer(
        canvas,
        Rect.fromLTWH(drawLeft, drawY, b.width * w, blockHeight - 1.5),
        _colorFor(b.colorIndex),
        isFoundation: i == 0,
      );
    }

    // Draw falling trimmed offcuts & missed containers with rotation.
    for (final f in game.falling) {
      final fy = baseY - (f.level + 1) * blockHeight + scrollPx + f.dy * blockHeight * 3.5;
      final rect = Rect.fromLTWH(f.left * w, fy, f.width * w, blockHeight - 1.5);
      canvas.save();
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.rotate(f.angle);
      _paintContainer(
        canvas,
        Rect.fromCenter(
          center: Offset.zero,
          width: rect.width,
          height: rect.height,
        ),
        _colorFor(f.colorIndex),
      );
      canvas.restore();
    }

    // Draw landing dust & spark particles.
    for (final p in game.particles) {
      final py = baseY - p.y * blockHeight + scrollPx;
      final paint = Paint()
        ..color = (p.isGold ? const Color(0xFFFDE047) : Colors.white)
            .withValues(alpha: p.life.clamp(0.0, 1.0) * 0.85);
      canvas.drawCircle(Offset(p.x * w, py), p.size, paint);
    }

    // Draw overhead industrial tower crane + suspended active container.
    _paintTowerCrane(canvas, size, blockHeight);
  }

  void _paintSkyAndBackdrop(Canvas canvas, Size size, double scrollPx) {
    final floors = game.containersPlaced;
    final phase = (floors / 10.0).clamp(0.0, 3.0);

    Color topColor;
    Color midColor;
    Color botColor;
    if (phase < 1.0) {
      topColor = Color.lerp(const Color(0xFF0F2942), const Color(0xFF3B1D5E), phase)!;
      midColor = Color.lerp(const Color(0xFF1D4ED8), const Color(0xFFEA580C), phase)!;
      botColor = Color.lerp(const Color(0xFF7DD3FC), const Color(0xFFFDBA74), phase)!;
    } else if (phase < 2.0) {
      final t = phase - 1.0;
      topColor = Color.lerp(const Color(0xFF3B1D5E), const Color(0xFF090D1F), t)!;
      midColor = Color.lerp(const Color(0xFFEA580C), const Color(0xFF6D28D9), t)!;
      botColor = Color.lerp(const Color(0xFFFDBA74), const Color(0xFFFB7185), t)!;
    } else {
      final t = (phase - 2.0).clamp(0.0, 1.0);
      topColor = Color.lerp(const Color(0xFF090D1F), const Color(0xFF020617), t)!;
      midColor = Color.lerp(const Color(0xFF6D28D9), const Color(0xFF0F172A), t)!;
      botColor = Color.lerp(const Color(0xFFFB7185), const Color(0xFF1E293B), t)!;
    }

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topColor, midColor, botColor],
        ).createShader(Offset.zero & size),
    );

    // Stars appear as tower climbs into twilight & night.
    if (phase > 1.1) {
      final starAlpha = ((phase - 1.1) / 1.2).clamp(0.0, 0.85);
      final starPaint = Paint()..color = Colors.white.withValues(alpha: starAlpha);
      for (var i = 0; i < 24; i++) {
        final sx = ((i * 73 + 19) % 100) / 100.0 * size.width;
        final sy = ((i * 41 + 11) % 55) / 100.0 * size.height;
        canvas.drawCircle(Offset(sx, sy), (i % 3 == 0) ? 1.8 : 1.1, starPaint);
      }
    }

    // Distant skyline silhouettes with lit windows scrolling down as tower rises.
    final skylineShift = math.min(size.height * 0.45, scrollPx * 0.25);
    final skylineBase = size.height * 0.88 + skylineShift;
    if (skylineBase < size.height + 160) {
      final cityPaint = Paint()..color = Colors.black.withValues(alpha: 0.26);
      final winPaint = Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.28);
      const heights = [0.18, 0.26, 0.14, 0.31, 0.22, 0.28, 0.16, 0.24];
      final colW = size.width / heights.length;
      for (var i = 0; i < heights.length; i++) {
        final bh = size.height * heights[i];
        final bx = i * colW;
        final by = skylineBase - bh;
        canvas.drawRect(
          Rect.fromLTWH(bx, by, colW - 2, bh + 120),
          cityPaint,
        );
        for (double wy = by + 10; wy < skylineBase - 14; wy += 16) {
          for (double wx = bx + 6; wx < bx + colW - 10; wx += 11) {
            if (((wx.toInt() + wy.toInt() + i) % 3) != 0) {
              canvas.drawRect(Rect.fromLTWH(wx, wy, 5, 7), winPaint);
            }
          }
        }
      }
    }
  }

  void _paintGroundSite(Canvas canvas, double w, double h, double groundY) {
    // Concrete pad
    canvas.drawRect(
      Rect.fromLTWH(0, groundY, w, h - groundY + 80),
      Paint()..color = const Color(0xFF1E293B),
    );
    // Hazard curb stripe
    final stripePaint = Paint()..color = const Color(0xFFF59E0B);
    canvas.drawRect(
      Rect.fromLTWH(0, groundY - 4, w, 5),
      stripePaint,
    );
    final darkStripe = Paint()..color = const Color(0xFF111827);
    for (double x = 0; x < w; x += 28) {
      canvas.drawRect(Rect.fromLTWH(x, groundY - 4, 14, 5), darkStripe);
    }
  }

  void _paintTowerCrane(Canvas canvas, Size size, double blockHeight) {
    final w = size.width;
    final h = size.height;
    final jibY = h * 0.225;
    final mastX = w * 0.08;
    final craneYellow = Paint()
      ..color = const Color(0xFFF59E0B)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;
    final craneFill = Paint()..color = const Color(0xFFD97706);
    final darkSteel = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 2.0;

    // Vertical crane mast on the left side (with 3D back-chord depth)
    final craneBack = Paint()
      ..color = const Color(0xFFB45309)
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(mastX - 4, h * 0.9 - 3), Offset(mastX - 4, jibY - 29), craneBack);
    canvas.drawLine(Offset(mastX + 12, h * 0.9 - 3), Offset(mastX + 12, jibY - 29), craneBack);
    canvas.drawLine(Offset(mastX - 8, h * 0.9), Offset(mastX - 8, jibY - 26), craneYellow);
    canvas.drawLine(Offset(mastX + 8, h * 0.9), Offset(mastX + 8, jibY - 26), craneYellow);
    for (double y = jibY - 18; y < h * 0.9; y += 22) {
      canvas.drawLine(Offset(mastX - 8, y), Offset(mastX + 8, y + 14), craneYellow);
      canvas.drawLine(Offset(mastX + 8, y), Offset(mastX - 8, y + 14), craneYellow);
    }

    // Apex peak + warning beacon + suspension cables to jib boom
    final apex = Offset(mastX, jibY - 34);
    canvas.drawLine(apex, Offset(w * 0.92, jibY), darkSteel);
    canvas.drawLine(apex, Offset(mastX - 24, jibY), darkSteel);
    canvas.drawCircle(
      apex,
      6.5,
      Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      apex,
      3.0,
      Paint()..color = const Color(0xFFFDE047),
    );

    // Counterweight concrete blocks on counter-jib
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(mastX - 30, jibY - 8, 22, 16),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF475569),
    );
    canvas.drawRect(
      Rect.fromLTWH(mastX - 28, jibY - 4, 18, 3),
      Paint()..color = const Color(0xFFF59E0B),
    );

    // Horizontal jib boom (3D back chord + front lattice)
    canvas.drawLine(Offset(mastX - 24, jibY - 3), Offset(w * 0.96 + 4, jibY - 3), craneBack);
    canvas.drawLine(Offset(mastX - 28, jibY), Offset(w * 0.96, jibY), craneYellow);
    canvas.drawLine(Offset(mastX - 28, jibY + 12), Offset(w * 0.96, jibY + 12), craneYellow);
    for (double x = mastX; x < w * 0.94; x += 22) {
      canvas.drawLine(Offset(x, jibY), Offset(x + 11, jibY + 12), craneYellow);
      canvas.drawLine(Offset(x + 11, jibY + 12), Offset(x + 22, jibY), craneYellow);
    }

    // Operator cab near mast
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(mastX + 10, jibY + 14, 18, 16),
        const Radius.circular(4),
      ),
      craneFill,
    );
    canvas.drawRect(
      Rect.fromLTWH(mastX + 16, jibY + 17, 9, 8),
      Paint()..color = const Color(0xFF7DD3FC),
    );

    if (game.isOver) return;

    // Moving trolley + cable + hook + suspended 3D shipping container
    final trolleyX = game.craneTrolleyX * w;
    final containerLeft = game.activeLeft * w;
    final containerWidth = game.activeWidth * w;
    final containerY = jibY + 56;

    // Trolley carriage with dual pulley wheels
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(trolleyX, jibY + 12), width: 30, height: 11),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF0F172A),
    );
    canvas.drawCircle(
      Offset(trolleyX - 8, jibY + 12),
      3.2,
      Paint()..color = const Color(0xFF94A3B8),
    );
    canvas.drawCircle(
      Offset(trolleyX + 8, jibY + 12),
      3.2,
      Paint()..color = const Color(0xFF94A3B8),
    );

    // Twin steel hoist cables
    final hookY = containerY - 14;
    final cablePaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1.8;
    canvas.drawLine(Offset(trolleyX - 3.5, jibY + 17), Offset(trolleyX - 3.5, hookY), cablePaint);
    canvas.drawLine(Offset(trolleyX + 3.5, jibY + 17), Offset(trolleyX + 3.5, hookY), cablePaint);

    // Sheave hook block, spreader bar & slings
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(trolleyX, hookY), width: 14, height: 10),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFF59E0B),
    );
    final spreaderW = math.max(24.0, containerWidth * 0.55);
    canvas.drawLine(
      Offset(trolleyX - spreaderW / 2, hookY + 7),
      Offset(trolleyX + spreaderW / 2, hookY + 7),
      Paint()
        ..color = const Color(0xFF334155)
        ..strokeWidth = 3.0,
    );
    final slingPaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 1.6;
    canvas.drawLine(
      Offset(trolleyX - spreaderW / 2, hookY + 7),
      Offset(containerLeft + 6, containerY),
      slingPaint,
    );
    canvas.drawLine(
      Offset(trolleyX + spreaderW / 2, hookY + 7),
      Offset(containerLeft + containerWidth - 6, containerY),
      slingPaint,
    );

    // Suspended shipping container
    _paintContainer(
      canvas,
      Rect.fromLTWH(containerLeft, containerY, containerWidth, blockHeight - 1.5),
      _colorFor(game.tower.length),
    );
  }

  void _paintContainer(
    Canvas canvas,
    Rect rect,
    Color baseColor, {
    bool isFoundation = false,
  }) {
    // 3D isometric-perspective depth vector (top + right side faces visible)
    final depthX = math.min(11.0, math.max(3.5, rect.width * 0.08));
    final depthY = depthX * 0.68;

    final lighter = Color.lerp(baseColor, Colors.white, 0.24)!;
    final roofLight = Color.lerp(baseColor, Colors.white, 0.36)!;
    final roofDark = Color.lerp(baseColor, Colors.black, 0.06)!;
    final darker = Color.lerp(baseColor, Colors.black, 0.30)!;
    final sideTop = Color.lerp(baseColor, Colors.black, 0.34)!;
    final sideBot = Color.lerp(baseColor, Colors.black, 0.54)!;

    // Contact drop shadow beneath container onto the one below
    canvas.drawRect(
      Rect.fromLTWH(rect.left + 2, rect.bottom, math.max(0, rect.width - 2), 4.5),
      Paint()..color = Colors.black.withValues(alpha: 0.32),
    );

    // 1. Top face (parallelogram)
    final topFace = Path()
      ..moveTo(rect.left, rect.top)
      ..lineTo(rect.left + depthX, rect.top - depthY)
      ..lineTo(rect.right + depthX, rect.top - depthY)
      ..lineTo(rect.right, rect.top)
      ..close();
    canvas.drawPath(
      topFace,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [roofLight, roofDark],
        ).createShader(Rect.fromLTWH(rect.left, rect.top - depthY, rect.width + depthX, depthY)),
    );
    // Roof corrugation highlights
    if (!isFoundation && rect.width > 24) {
      final roofRib = Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..strokeWidth = 1.0;
      for (double x = rect.left + 10; x < rect.right - 6; x += 12) {
        canvas.drawLine(
          Offset(x, rect.top - 0.5),
          Offset(x + depthX, rect.top - depthY + 0.5),
          roofRib,
        );
      }
    }

    // 2. Right side face (parallelogram with container end-doors & locking bars)
    final sideFace = Path()
      ..moveTo(rect.right, rect.top)
      ..lineTo(rect.right + depthX, rect.top - depthY)
      ..lineTo(rect.right + depthX, rect.bottom - depthY)
      ..lineTo(rect.right, rect.bottom)
      ..close();
    canvas.drawPath(
      sideFace,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sideTop, sideBot],
        ).createShader(Rect.fromLTWH(rect.right, rect.top - depthY, depthX, rect.height + depthY)),
    );
    if (!isFoundation && depthX >= 6 && rect.height >= 16) {
      final barPaint = Paint()
        ..color = const Color(0xFF94A3B8).withValues(alpha: 0.65)
        ..strokeWidth = 1.1;
      final bx1 = rect.right + depthX * 0.35;
      final by1 = rect.top - depthY * 0.35;
      canvas.drawLine(Offset(bx1, by1 + 3), Offset(bx1, by1 + rect.height - 3), barPaint);
      final bx2 = rect.right + depthX * 0.7;
      final by2 = rect.top - depthY * 0.7;
      canvas.drawLine(Offset(bx2, by2 + 3), Offset(bx2, by2 + rect.height - 3), barPaint);
    }

    // 3. Front face (3D metallic gradient + structural rails + corrugated ribs)
    final frontRect = rect;
    canvas.drawRect(
      frontRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lighter, baseColor, darker],
        ).createShader(frontRect),
    );

    // Top & bottom structural header/sill rails
    canvas.drawRect(
      Rect.fromLTWH(rect.left + 1, rect.top + 1, math.max(0, rect.width - 2), 3.0),
      Paint()..color = Colors.white.withValues(alpha: 0.34),
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.left + 1, rect.bottom - 3.2, math.max(0, rect.width - 2), 2.4),
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );

    // Corrugated vertical container ribs (shadow + highlight pair)
    if (!isFoundation && rect.width > 16) {
      final ribShadow = Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..strokeWidth = 1.5;
      final ribLight = Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..strokeWidth = 1.1;
      for (double x = rect.left + 8; x < rect.right - 6; x += 9) {
        canvas.drawLine(Offset(x, rect.top + 4.5), Offset(x, rect.bottom - 4.0), ribShadow);
        canvas.drawLine(Offset(x + 1.5, rect.top + 4.5), Offset(x + 1.5, rect.bottom - 4.0), ribLight);
      }
      // Subtle container serial stencil plate on left side
      if (rect.width > 56) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(rect.left + 9, rect.top + 6, 18, 6),
            const Radius.circular(1.5),
          ),
          Paint()..color = Colors.white.withValues(alpha: 0.72),
        );
      }
    } else if (isFoundation) {
      // Concrete foundation hazard stripe
      final hazard = Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.8);
      for (double x = rect.left + 6; x < rect.right - 10; x += 22) {
        canvas.drawRect(Rect.fromLTWH(x, rect.top + 5, 10, 4), hazard);
      }
    }

    // Crisp 3D edge outlines + corner castings
    final edgePaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.drawRect(frontRect, edgePaint);
    canvas.drawPath(topFace, edgePaint);
    canvas.drawPath(sideFace, edgePaint);

    if (rect.width >= 18) {
      final cornerPaint = Paint()..color = const Color(0xFF0F172A);
      canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, 4.5, 4.5), cornerPaint);
      canvas.drawRect(Rect.fromLTWH(rect.right - 4.5, rect.top, 4.5, 4.5), cornerPaint);
      canvas.drawRect(Rect.fromLTWH(rect.left, rect.bottom - 4.5, 4.5, 4.5), cornerPaint);
      canvas.drawRect(Rect.fromLTWH(rect.right - 4.5, rect.bottom - 4.5, 4.5, 4.5), cornerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CraneTowerPainter oldDelegate) => true;
}
