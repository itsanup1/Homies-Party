import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/sound_service.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'tug_arena_painter.dart';
import 'tug_hud_widgets.dart';
import 'tug_of_war_logic.dart';

/// Visually rich 2-player simultaneous multi-touch (and optional VS CPU)
/// Tap Tug-of-War duel set in an outdoor wooden lakeside arena with
/// 6 distinct animated 3D-cartoon characters, dynamic rope & knot,
/// strength meter with sparks, power boost, and glowing TAP TO PULL controls.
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
  Timer? _matchTimer;
  Timer? _cpuTimer;
  Timer? _p1StumbleTimer;
  Timer? _p2StumbleTimer;
  Timer? _p1PowerTimer;
  Timer? _p2PowerTimer;

  /// Maps active pointer ID -> player zone (1 or 2) to enforce per-pointer isolation.
  final Map<int, int> _activePointerZone = {};
  bool _p1Pressed = false;
  bool _p2Pressed = false;
  bool _p1Stumbling = false;
  bool _p2Stumbling = false;
  bool _vsCpu = false;
  double _ropeShake = 0.0;
  double _screenShake = 0.0;

  @override
  void initState() {
    super.initState();
    SoundService.instance.preloadGame('tug');
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    if (widget.skipCountdown) {
      _game.startNow();
      _startMatchTimer();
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
        SoundService.instance.play('tug_start');
        t.cancel();
        _startMatchTimer();
      } else {
        SoundService.instance.playClick();
      }
    });
  }

  void _startMatchTimer() {
    _matchTimer?.cancel();
    _matchTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_game.phase != TugPhase.playing) {
        t.cancel();
        return;
      }
      setState(() => _game.tickMatchTimer());
      if (_game.phase == TugPhase.finished) {
        t.cancel();
        _cpuTimer?.cancel();
        SoundService.instance.play('tug_cheer');
        SoundService.instance.play('tug_win');
      }
    });
    _maybeStartCpu();
  }

  void _maybeStartCpu() {
    _cpuTimer?.cancel();
    if (!_vsCpu || _game.phase != TugPhase.playing) return;
    _cpuTimer = Timer.periodic(const Duration(milliseconds: 270), (t) {
      if (!mounted || !_vsCpu || _game.phase != TugPhase.playing) {
        t.cancel();
        return;
      }
      _performPull(1);
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _matchTimer?.cancel();
    _cpuTimer?.cancel();
    _p1StumbleTimer?.cancel();
    _p2StumbleTimer?.cancel();
    _p1PowerTimer?.cancel();
    _p2PowerTimer?.cancel();
    _ambientCtrl.dispose();
    SoundService.instance.stopAll();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event, int zonePlayer) {
    if (_activePointerZone.containsKey(event.pointer)) return;
    _activePointerZone[event.pointer] = zonePlayer;
    if (_game.phase != TugPhase.playing) return;
    _performPull(zonePlayer);
  }

  void _performPull(int zonePlayer) {
    if (_game.phase != TugPhase.playing) return;
    HapticFeedback.lightImpact();

    final prevPos = _game.position;
    setState(() {
      if (zonePlayer == 1) {
        _p1Pressed = true;
      } else {
        _p2Pressed = true;
      }
      _ropeShake = zonePlayer == 1 ? -1.0 : 1.0;
      _game.pull(zonePlayer);

      // Power surge check: if player's power bar reaches full, auto-trigger or allow button
      if (zonePlayer == 1 && _game.p1Power >= 1.0 && !_game.p1PowerActive) {
        _activatePowerBoost(1);
      } else if (zonePlayer == 2 && _game.p2Power >= 1.0 && !_game.p2PowerActive) {
        _activatePowerBoost(2);
      }

      final delta = (_game.position - prevPos).abs();
      if (delta >= 2) {
        _screenShake = 3.5;
        if (zonePlayer == 1) {
          _triggerStumble(2);
        } else {
          _triggerStumble(1);
        }
      } else {
        _screenShake = 1.2;
      }
    });

    if (_game.phase == TugPhase.finished) {
      _matchTimer?.cancel();
      _cpuTimer?.cancel();
      SoundService.instance.play('tug_cheer');
      SoundService.instance.play('tug_win');
    } else {
      SoundService.instance.playVariant('tug_effort', 4);
      if ((_game.p1Taps + _game.p2Taps) % 5 == 0) {
        SoundService.instance.playVariant('tug_creak', 4, volume: 0.7);
      }
    }
  }

  void _activatePowerBoost(int player) {
    if (_game.activatePower(player)) {
      HapticFeedback.mediumImpact();
      if (player == 1) {
        _p1PowerTimer?.cancel();
        _p1PowerTimer = Timer(const Duration(milliseconds: 2400), () {
          if (mounted) setState(() => _game.p1PowerActive = false);
        });
      } else {
        _p2PowerTimer?.cancel();
        _p2PowerTimer = Timer(const Duration(milliseconds: 2400), () {
          if (mounted) setState(() => _game.p2PowerActive = false);
        });
      }
    }
  }

  void _triggerStumble(int victim) {
    if (victim == 1) {
      _p1Stumbling = true;
      _p1StumbleTimer?.cancel();
      _p1StumbleTimer = Timer(const Duration(milliseconds: 280), () {
        if (mounted) setState(() => _p1Stumbling = false);
      });
    } else {
      _p2Stumbling = true;
      _p2StumbleTimer?.cancel();
      _p2StumbleTimer = Timer(const Duration(milliseconds: 280), () {
        if (mounted) setState(() => _p2Stumbling = false);
      });
    }
  }

  void _onPointerEnd(PointerEvent event) {
    final zone = _activePointerZone.remove(event.pointer);
    if (zone == 1 || zone == 2) {
      setState(() {
        if (zone == 1) _p1Pressed = false;
        if (zone == 2) _p2Pressed = false;
        _ropeShake = 0.0;
        _screenShake = 0.0;
      });
    }
  }

  void _rematch() {
    _activePointerZone.clear();
    _matchTimer?.cancel();
    _cpuTimer?.cancel();
    setState(() {
      _p1Pressed = false;
      _p2Pressed = false;
      _p1Stumbling = false;
      _p2Stumbling = false;
      _ropeShake = 0.0;
      _screenShake = 0.0;
      _game.rematch();
      if (widget.skipCountdown) {
        _game.startNow();
        _startMatchTimer();
      } else {
        _startCountdown();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final redOrbs = (_game.p1Wins % 3) + (_game.normalized < -0.15 ? 1 : 0);
    final blueOrbs = (_game.p2Wins % 3) + (_game.normalized > 0.15 ? 1 : 0);

    return Scaffold(
      body: Stack(
        children: [
          // 1. Outdoor mountain-lake backdrop
          Positioned.fill(
            child: Image.asset(
              'assets/games/tug_of_war/arena_backdrop.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF3E9BF7), Color(0xFF93D8FF), Color(0xFF428A5B)],
                  ),
                ),
              ),
            ),
          ),

          // 2. Main Interactive Arena & HUD
          SafeArea(
            child: AnimatedBuilder(
              animation: _ambientCtrl,
              builder: (context, _) {
                final shakeX = _screenShake *
                    ((_p1Pressed ? -1.0 : 1.0) * math.sin(_ambientCtrl.value * math.pi * 6));
                return Transform.translate(
                  offset: Offset(shakeX, 0),
                  child: Column(
                    children: [
                      // TOP HUD: Row 1 (Back + Red Team | Blue Team), Row 2 (TUG OF WAR DUEL + Timer)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2, right: 6),
                                    child: AppBackButton(),
                                  ),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.topLeft,
                                      child: TugTeamHudCard(
                                        isRed: true,
                                        score: _game.p1DisplayScore,
                                        activeOrbs: redOrbs.clamp(1, 3),
                                        spriteKey: const Key('tug_p1_sprite'),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.topRight,
                                child: TugTeamHudCard(
                                  isRed: false,
                                  score: _game.p2DisplayScore,
                                  activeOrbs: blueOrbs.clamp(1, 3),
                                  spriteKey: const Key('tug_p2_sprite'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: TugCenterTitleAndTimer(
                          secondsRemaining: _game.secondsRemaining,
                        ),
                      ),

                      // Mode pill (2P DUEL / VS CPU)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 2),
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _vsCpu = !_vsCpu;
                              _maybeStartCpu();
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.42),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: Colors.white30),
                            ),
                            child: Text(
                              _vsCpu ? 'MODE: VS CPU (TAP TO SWITCH)' : 'MODE: 2P DUEL (LEFT vs RIGHT)',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // WOODEN ARENA + 6 CHARACTERS + ROPE + FLOATING BOTTOM CONTROLS
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(end: _game.normalized),
                                duration: const Duration(milliseconds: 110),
                                curve: Curves.easeOutCubic,
                                builder: (context, smoothNorm, _) {
                                  return CustomPaint(
                                    painter: TugArenaPainter(
                                      normalized: smoothNorm,
                                      p1Taps: _game.p1Taps,
                                      p2Taps: _game.p2Taps,
                                      p1Pressed: _p1Pressed,
                                      p2Pressed: _p2Pressed,
                                      p1PowerActive: _game.p1PowerActive,
                                      p2PowerActive: _game.p2PowerActive,
                                      phase: _game.phase,
                                      winner: _game.winner,
                                      ambient: _ambientCtrl.value,
                                      ropeShake: _ropeShake,
                                      p1Stumbling: _p1Stumbling,
                                      p2Stumbling: _p2Stumbling,
                                    ),
                                    child: const SizedBox.expand(),
                                  );
                                },
                              ),
                            ),
                            // BOTTOM CONTROLS floating over wooden deck
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.0),
                                      Colors.black.withValues(alpha: 0.42),
                                    ],
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    // Left: Red Team Pull & Power Zone (Key('tug_p1_zone'))
                                    Listener(
                                      key: const Key('tug_p1_zone'),
                                      behavior: HitTestBehavior.opaque,
                                      onPointerDown: (e) {
                                        _onPointerDown(e, 1);
                                        if (_game.p1Power >= 0.35 && !_game.p1PowerActive) {
                                          _activatePowerBoost(1);
                                        }
                                      },
                                      onPointerUp: _onPointerEnd,
                                      onPointerCancel: _onPointerEnd,
                                      child: TugPowerButton(
                                        charge: _game.p1Power,
                                        active: _game.p1PowerActive,
                                        pressed: _p1Pressed,
                                      ),
                                    ),

                                    const SizedBox(width: 10),

                                    // Center: Strength Meter
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween<double>(end: _game.normalized),
                                          duration: const Duration(milliseconds: 110),
                                          curve: Curves.easeOutCubic,
                                          builder: (context, smoothNorm, _) {
                                            return TugStrengthMeter(
                                              normalized: smoothNorm,
                                              ambient: _ambientCtrl.value,
                                            );
                                          },
                                        ),
                                      ),
                                    ),

                                    const SizedBox(width: 10),

                                    // Right: Glowing Green TAP TO PULL! Zone (Key('tug_p2_zone'))
                                    Listener(
                                      key: const Key('tug_p2_zone'),
                                      behavior: HitTestBehavior.opaque,
                                      onPointerDown: (e) => _onPointerDown(e, 2),
                                      onPointerUp: _onPointerEnd,
                                      onPointerCancel: _onPointerEnd,
                                      child: TugTapToPullButton(
                                        pressed: _p2Pressed,
                                        pulse: _ambientCtrl.value,
                                        isPlaying: _game.phase == TugPhase.playing,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          if (_game.phase == TugPhase.countdown) _countdownOverlay(),
          if (_game.phase == TugPhase.finished) _winnerOverlay(),
        ],
      ),
    );
  }

  Widget _countdownOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: Colors.black.withValues(alpha: 0.35),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'GET READY!',
                  style: AppTextStyles.heading.copyWith(
                    color: Colors.white,
                    letterSpacing: 1.5,
                    shadows: const [Shadow(color: Colors.black87, blurRadius: 8)],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${_game.countdown}',
                  style: const TextStyle(
                    fontFamily: 'LilitaOne',
                    fontSize: 84,
                    fontWeight: FontWeight.w900,
                    color: AppPalette.confetti,
                    shadows: [
                      Shadow(color: Colors.black87, offset: Offset(0, 4), blurRadius: 10),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _winnerOverlay() {
    final isRedWin = _game.winner == 1;
    final winColor = isRedWin ? const Color(0xFFFF3E42) : const Color(0xFF2D8EFF);
    final label = isRedWin ? 'RED TEAM WINS!' : 'BLUE TEAM WINS!';

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.65),
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF2A1864), Color(0xFF160B3B)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: winColor, width: 3),
              boxShadow: [
                BoxShadow(
                  color: winColor.withValues(alpha: 0.5),
                  blurRadius: 24,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/games/objects/custom_3d/trophy_gold.png',
                  width: 72,
                  height: 72,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.emoji_events_rounded,
                    size: 64,
                    color: AppPalette.confetti,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: AppTextStyles.title.copyWith(
                    color: winColor,
                    fontWeight: FontWeight.w900,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Red Taps: ${_game.p1Taps}  ·  Blue Taps: ${_game.p2Taps}\nWins: ${_game.p1Wins} – ${_game.p2Wins}',
                  style: AppTextStyles.body.copyWith(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        text: 'Exit',
                        variant: AppButtonVariant.secondary,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppButton(
                        text: 'Play Again',
                        onPressed: _rematch,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
