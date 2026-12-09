import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/sound_service.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'tug_of_war_logic.dart';

/// Fast-paced 2-player local simultaneous multi-touch Tap Tug-of-War.
/// Features a cartoon park/stadium arena where both characters grip and pull
/// the same braided rope, animated effort/dust effects, and 3D trophy win UI.
class TugOfWarScreen extends StatefulWidget {
  final TugOfWarGame? game;
  final bool skipCountdown;

  const TugOfWarScreen({
    super.key,
    this.game,
    this.skipCountdown = false,
  });

  @override
  State<TugOfWarScreen> createState() => _TugOfWarScreenState();
}

class _TugOfWarScreenState extends State<TugOfWarScreen>
    with SingleTickerProviderStateMixin {
  late final TugOfWarGame _game = widget.game ?? TugOfWarGame();
  late final AnimationController _ambientCtrl;
  Timer? _countdownTimer;

  /// Maps active pointer ID -> player zone (1 or 2) to enforce per-pointer zone isolation.
  final Map<int, int> _activePointerZone = {};
  bool _p1Pressed = false;
  bool _p2Pressed = false;
  double _ropeShake = 0.0;

  @override
  void initState() {
    super.initState();
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    if (widget.skipCountdown) {
      _game.startNow();
    } else {
      _startCountdown();
    }
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _game.tickCountdown());
      if (_game.phase == TugPhase.playing) {
        SoundService.instance.playSwitch();
      } else {
        SoundService.instance.playClick();
      }
      if (_game.phase != TugPhase.countdown) {
        t.cancel();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _ambientCtrl.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event, int zonePlayer) {
    // Reject if this pointer ID is already active in another zone
    if (_activePointerZone.containsKey(event.pointer)) return;
    _activePointerZone[event.pointer] = zonePlayer;

    if (_game.phase != TugPhase.playing) return;
    HapticFeedback.lightImpact();
    setState(() {
      if (zonePlayer == 1) {
        _p1Pressed = true;
      } else {
        _p2Pressed = true;
      }
      _ropeShake = zonePlayer == 1 ? -1.0 : 1.0;
      _game.pull(zonePlayer);
    });
    if (_game.phase == TugPhase.finished) {
      SoundService.instance.playWin();
    } else {
      SoundService.instance.playTap();
    }
  }

  void _onPointerEnd(PointerEvent event) {
    final zone = _activePointerZone.remove(event.pointer);
    if (zone == 1 || zone == 2) {
      setState(() {
        if (zone == 1) _p1Pressed = false;
        if (zone == 2) _p2Pressed = false;
        _ropeShake = 0.0;
      });
    }
  }

  void _rematch() {
    _activePointerZone.clear();
    setState(() {
      _p1Pressed = false;
      _p2Pressed = false;
      _ropeShake = 0.0;
      _game.rematch();
      if (widget.skipCountdown) {
        _game.startNow();
      } else {
        _startCountdown();
      }
    });
  }

  String _spriteAssetFor(int player, int taps) {
    final colorName = player == 1 ? 'pink' : 'yellow';
    String pose;
    if (_game.phase == TugPhase.countdown) {
      pose = 'idle';
    } else if (_game.phase == TugPhase.finished) {
      pose = _game.winner == player ? 'jump' : 'hit';
    } else {
      pose = taps == 0 ? 'idle' : (taps.isOdd ? 'walk_a' : 'walk_b');
    }
    return 'assets/games/characters/kenney_new-platformer-pack/character_${colorName}_$pose.png';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppPalette.backgroundGradient),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  // Player 1 zone (Top, rotated 180 deg for face-to-face play)
                  Expanded(
                    flex: 5,
                    child: Listener(
                      key: const Key('tug_p1_zone'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) => _onPointerDown(e, 1),
                      onPointerUp: _onPointerEnd,
                      onPointerCancel: _onPointerEnd,
                      child: Transform.rotate(
                        angle: math.pi,
                        child: _zoneContent(
                          player: 1,
                          title: 'PLAYER 1',
                          color: AppPalette.candy,
                          taps: _game.p1Taps,
                          wins: _game.p1Wins,
                          pressed: _p1Pressed,
                        ),
                      ),
                    ),
                  ),

                  // Center cartoon stadium arena: two characters pulling the SAME rope
                  _centerCartoonArena(),

                  // Player 2 zone (Bottom)
                  Expanded(
                    flex: 5,
                    child: Listener(
                      key: const Key('tug_p2_zone'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) => _onPointerDown(e, 2),
                      onPointerUp: _onPointerEnd,
                      onPointerCancel: _onPointerEnd,
                      child: _zoneContent(
                        player: 2,
                        title: 'PLAYER 2',
                        color: AppPalette.confetti,
                        taps: _game.p2Taps,
                        wins: _game.p2Wins,
                        pressed: _p2Pressed,
                      ),
                    ),
                  ),
                ],
              ),

              // Top-left Exit button
              const Positioned(
                top: 8,
                left: 14,
                child: AppBackButton(),
              ),

              if (_game.phase == TugPhase.countdown) _countdownOverlay(),
              if (_game.phase == TugPhase.finished) _winnerOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _zoneContent({
    required int player,
    required String title,
    required Color color,
    required int taps,
    required int wins,
    required bool pressed,
  }) {
    final spritePath = _spriteAssetFor(player, taps);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 80),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: pressed ? 0.34 : 0.18),
            color.withValues(alpha: pressed ? 0.18 : 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: color.withValues(alpha: pressed ? 0.95 : 0.55),
          width: pressed ? 3 : 2,
        ),
        boxShadow: pressed
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  blurRadius: 16,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: pressed ? 0.90 : 1.0,
                  duration: const Duration(milliseconds: 70),
                  child: Image.asset(
                    spritePath,
                    key: Key('tug_p${player}_sprite'),
                    width: 48,
                    height: 48,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => Icon(
                      Icons.sports_kabaddi_rounded,
                      size: 40,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.heading.copyWith(color: color),
                    ),
                    Text(
                      'Taps: $taps  ·  Wins: $wins',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedScale(
              scale: pressed ? 0.93 : 1.0,
              duration: const Duration(milliseconds: 70),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 9),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      color,
                      color.withValues(alpha: 0.78),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.65), width: 1.8),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  _game.phase == TugPhase.playing ? 'TAP TO PULL!' : 'GET READY',
                  style: AppTextStyles.subheading.copyWith(
                    color: AppPalette.ink,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _centerCartoonArena() {
    // 0.0 = P1 win (left), 0.5 = center, 1.0 = P2 win (right)
    final progress = (_game.normalized + 1.0) / 2.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 126,
          child: AnimatedBuilder(
            animation: _ambientCtrl,
            builder: (context, _) {
              return LayoutBuilder(
                builder: (ctx, c) {
                  final w = c.maxWidth;
                  final markerX = (44.0 + progress * (w - 88.0 - 22.0))
                      .clamp(24.0, w - 46.0);
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _TugArenaScenePainter(
                            progress: progress,
                            p1Taps: _game.p1Taps,
                            p2Taps: _game.p2Taps,
                            p1Pressed: _p1Pressed,
                            p2Pressed: _p2Pressed,
                            phase: _game.phase,
                            winner: _game.winner,
                            ambient: _ambientCtrl.value,
                            ropeShake: _ropeShake,
                          ),
                        ),
                      ),
                      // Center marker hit/key widget tracked by tests
                      Positioned(
                        left: markerX,
                        top: 66,
                        child: Container(
                          key: const Key('tug_marker'),
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: const [
                              BoxShadow(color: Colors.black45, blurRadius: 5),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.flag_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _countdownOverlay() {
    return IgnorePointer(
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
          decoration: BoxDecoration(
            color: AppPalette.backgroundElevated.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppPalette.confetti, width: 3),
          ),
          child: Text(
            '${_game.countdown}',
            key: const Key('tug_countdown'),
            style: AppTextStyles.title.copyWith(fontSize: 48, color: AppPalette.confetti),
          ),
        ),
      ),
    );
  }

  Widget _winnerOverlay() {
    final winColor = _game.winner == 1 ? AppPalette.candy : AppPalette.confetti;
    return Container(
      color: Colors.black.withValues(alpha: 0.65),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppPalette.backgroundElevated,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: winColor, width: 3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/games/objects/custom_3d/trophy_gold.png',
              width: 78,
              height: 78,
              errorBuilder: (_, _, _) => Image.asset(
                _spriteAssetFor(_game.winner, 1),
                width: 72,
                height: 72,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Player ${_game.winner} Wins!',
              key: const Key('tug_winner'),
              style: AppTextStyles.title.copyWith(color: winColor),
            ),
            const SizedBox(height: 8),
            Text(
              'P1: ${_game.p1Taps} taps  ·  P2: ${_game.p2Taps} taps',
              style: AppTextStyles.body,
            ),
            const SizedBox(height: 18),
            AppButton(
              key: const Key('tug_rematch'),
              text: 'Rematch',
              width: double.infinity,
              onPressed: _rematch,
            ),
            const SizedBox(height: 10),
            TextButton(
              key: const Key('tug_exit'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Exit'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TugArenaScenePainter extends CustomPainter {
  final double progress;
  final int p1Taps;
  final int p2Taps;
  final bool p1Pressed;
  final bool p2Pressed;
  final TugPhase phase;
  final int winner;
  final double ambient;
  final double ropeShake;

  _TugArenaScenePainter({
    required this.progress,
    required this.p1Taps,
    required this.p2Taps,
    required this.p1Pressed,
    required this.p2Pressed,
    required this.phase,
    required this.winner,
    required this.ambient,
    required this.ropeShake,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final groundY = h * 0.72;

    // 1. Outdoor cartoon sky + soft clouds + festival bunting
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, groundY),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0EA5E9), Color(0xFFBAE6FD)],
        ).createShader(Rect.fromLTWH(0, 0, w, groundY)),
    );

    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.75);
    final drift = (ambient - 0.5) * 6;
    canvas.drawCircle(Offset(w * 0.18 + drift, h * 0.20), 14, cloudPaint);
    canvas.drawCircle(Offset(w * 0.23 + drift, h * 0.18), 18, cloudPaint);
    canvas.drawCircle(Offset(w * 0.78 - drift, h * 0.22), 15, cloudPaint);
    canvas.drawCircle(Offset(w * 0.83 - drift, h * 0.20), 12, cloudPaint);

    // Distant rolling park hills
    final hillPath = Path()
      ..moveTo(0, groundY)
      ..quadraticBezierTo(w * 0.25, groundY - 22, w * 0.52, groundY - 6)
      ..quadraticBezierTo(w * 0.78, groundY - 26, w, groundY - 4)
      ..lineTo(w, groundY)
      ..close();
    canvas.drawPath(hillPath, Paint()..color = const Color(0xFF22C55E).withValues(alpha: 0.55));

    // 2. Grass turf + mowed stripes + dirt pit + chalk center line
    canvas.drawRect(
      Rect.fromLTWH(0, groundY, w, h - groundY),
      Paint()..color = const Color(0xFF16A34A),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, groundY, w, 5),
      Paint()..color = const Color(0xFF4ADE80),
    );
    // Mud/dirt center pit
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.5, groundY + 14), width: w * 0.24, height: 18),
        const Radius.circular(9),
      ),
      Paint()..color = const Color(0xFF78350F).withValues(alpha: 0.65),
    );
    // Chalk center line
    canvas.drawLine(
      Offset(w * 0.5, groundY - 6),
      Offset(w * 0.5, h),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 2.5,
    );

    // 3. Shared rope & character positions driven by game.normalized (`progress`)
    final ropeCenterX = 55.0 + progress * (w - 110.0);
    final ropeY = groundY - 14 + ropeShake * 1.6;
    final p1X = (ropeCenterX - 78).clamp(32.0, w - 130.0);
    final p2X = (ropeCenterX + 78).clamp(130.0, w - 32.0);

    // Draw continuous braided rope behind hands
    final ropeLeft = p1X - 18;
    final ropeRight = p2X + 18;
    canvas.drawLine(
      Offset(ropeLeft, ropeY + 2),
      Offset(ropeRight, ropeY + 2),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(ropeLeft, ropeY),
      Offset(ropeRight, ropeY),
      Paint()
        ..color = const Color(0xFFD97706)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    final strandPaint = Paint()
      ..color = const Color(0xFF92400E)
      ..strokeWidth = 2.0;
    for (double x = ropeLeft + 4; x < ropeRight - 4; x += 9) {
      canvas.drawLine(Offset(x, ropeY - 2.5), Offset(x + 4, ropeY + 2.5), strandPaint);
    }

    // Center cloth ribbon tied to rope
    final ribbon = Path()
      ..moveTo(ropeCenterX, ropeY + 2)
      ..lineTo(ropeCenterX - 6, ropeY + 18)
      ..lineTo(ropeCenterX, ropeY + 14)
      ..lineTo(ropeCenterX + 6, ropeY + 18)
      ..close();
    canvas.drawPath(ribbon, Paint()..color = const Color(0xFFEF4444));

    // 4. Draw both cartoon characters gripping and pulling the SAME rope
    _paintCartoonPuller(
      canvas,
      x: p1X,
      groundY: groundY,
      ropeY: ropeY,
      facingRight: true,
      color: AppPalette.candy,
      taps: p1Taps,
      pressed: p1Pressed,
      isWinner: phase == TugPhase.finished && winner == 1,
      isLoser: phase == TugPhase.finished && winner == 2,
    );
    _paintCartoonPuller(
      canvas,
      x: p2X,
      groundY: groundY,
      ropeY: ropeY,
      facingRight: false,
      color: AppPalette.confetti,
      taps: p2Taps,
      pressed: p2Pressed,
      isWinner: phase == TugPhase.finished && winner == 2,
      isLoser: phase == TugPhase.finished && winner == 1,
    );
  }

  void _paintCartoonPuller(
    Canvas canvas, {
    required double x,
    required double groundY,
    required double ropeY,
    required bool facingRight,
    required Color color,
    required int taps,
    required bool pressed,
    required bool isWinner,
    required bool isLoser,
  }) {
    final dir = facingRight ? 1.0 : -1.0;
    final stride = (taps.isOdd ? 1.0 : -1.0) * 3.0;
    final leanBack = isWinner ? 0.0 : (isLoser ? 0.32 : (pressed ? -0.34 : -0.22));
    final jumpOffset = isWinner ? -12.0 * (0.5 + ambient * 0.5) : 0.0;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, groundY + 3), width: 28, height: 8),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );

    // Dust puff when actively pulling
    if (pressed) {
      final dustPaint = Paint()..color = Colors.white.withValues(alpha: 0.65);
      canvas.drawCircle(Offset(x - dir * 18, groundY - 4), 4.5, dustPaint);
      canvas.drawCircle(Offset(x - dir * 24, groundY - 8), 3.0, dustPaint);
    }

    canvas.save();
    canvas.translate(x, groundY + jumpOffset);
    canvas.rotate(dir * leanBack);

    final outline = Paint()
      ..color = AppPalette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round;

    // Legs
    final legPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(-4, -14), Offset(-10 - stride * 0.5, 0), legPaint);
    canvas.drawLine(Offset(4, -14), Offset(10 + stride * 0.5, 0), legPaint);

    // Torso
    final torsoRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-10, -34, 20, 22),
      const Radius.circular(8),
    );
    canvas.drawRRect(torsoRect, Paint()..color = color);
    canvas.drawRRect(torsoRect, outline);

    // Head
    canvas.drawCircle(const Offset(0, -44), 11, Paint()..color = const Color(0xFFFDE68A));
    canvas.drawCircle(const Offset(0, -44), 11, outline);
    // Team headband
    canvas.drawRect(
      const Rect.fromLTWH(-10.5, -50, 21, 5),
      Paint()..color = color,
    );
    // Eye looking toward rope/opponent
    canvas.drawCircle(Offset(dir * 4.5, -43), 2.0, Paint()..color = AppPalette.ink);

    // Arms gripping the rope
    final armPaint = Paint()
      ..color = const Color(0xFFFDE68A)
      ..strokeWidth = 4.6
      ..strokeCap = StrokeCap.round;
    final handLocalY = ropeY - (groundY + jumpOffset) + 2;
    canvas.drawLine(Offset(dir * 4, -28), Offset(dir * 18, handLocalY), armPaint);
    canvas.drawCircle(Offset(dir * 18, handLocalY), 3.5, Paint()..color = color);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TugArenaScenePainter old) => true;
}
