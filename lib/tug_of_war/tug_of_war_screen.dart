import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'tug_of_war_logic.dart';

/// Fast-paced 2-player local simultaneous multi-touch Tap Tug-of-War.
/// Each pointer ID is bound on pointer-down to its zone so two players can tap
/// simultaneously without one finger triggering both zones.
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

class _TugOfWarScreenState extends State<TugOfWarScreen> {
  late final TugOfWarGame _game = widget.game ?? TugOfWarGame();
  Timer? _countdownTimer;

  /// Maps active pointer ID -> player zone (1 or 2) to enforce per-pointer zone isolation.
  final Map<int, int> _activePointerZone = {};

  @override
  void initState() {
    super.initState();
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
      if (_game.phase != TugPhase.countdown) {
        t.cancel();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event, int zonePlayer) {
    // Reject if this pointer ID is already active in another zone
    if (_activePointerZone.containsKey(event.pointer)) return;
    _activePointerZone[event.pointer] = zonePlayer;

    if (_game.phase != TugPhase.playing) return;
    HapticFeedback.lightImpact();
    setState(() {
      _game.pull(zonePlayer);
    });
  }

  void _onPointerEnd(PointerEvent event) {
    _activePointerZone.remove(event.pointer);
  }

  void _rematch() {
    _activePointerZone.clear();
    setState(() {
      _game.rematch();
      if (widget.skipCountdown) {
        _game.startNow();
      } else {
        _startCountdown();
      }
    });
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
                    child: Listener(
                      key: const Key('tug_p1_zone'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) => _onPointerDown(e, 1),
                      onPointerUp: _onPointerEnd,
                      onPointerCancel: _onPointerEnd,
                      child: Transform.rotate(
                        angle: 3.14159265,
                        child: _zoneContent(
                          player: 1,
                          title: 'PLAYER 1',
                          color: AppPalette.candy,
                          taps: _game.p1Taps,
                          wins: _game.p1Wins,
                        ),
                      ),
                    ),
                  ),

                  // Center progress bar & rope marker
                  _centerBar(),

                  // Player 2 zone (Bottom)
                  Expanded(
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
                      ),
                    ),
                  ),
                ],
              ),

              // Top-left Exit button
              const Positioned(
                top: 10,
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
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: AppTextStyles.heading.copyWith(color: color),
          ),
          const SizedBox(height: 6),
          Text(
            _game.phase == TugPhase.playing ? 'TAP FAST!' : 'READY',
            style: AppTextStyles.title.copyWith(fontSize: 26),
          ),
          const SizedBox(height: 6),
          Text(
            'Taps: $taps  ·  Wins: $wins',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  Widget _centerBar() {
    // 0.0 = P1 win, 0.5 = center, 1.0 = P2 win
    final progress = (_game.normalized + 1.0) / 2.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Column(
        children: [
          SizedBox(
            height: 36,
            child: LayoutBuilder(
              builder: (ctx, c) {
                final w = c.maxWidth;
                final markerX = (progress * (w - 28)).clamp(0.0, w - 28);
                return Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 14,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: const LinearGradient(
                          colors: [AppPalette.candy, AppPalette.confetti],
                        ),
                      ),
                    ),
                    // Center tick
                    Positioned(
                      left: w / 2 - 1.5,
                      child: Container(width: 3, height: 24, color: AppPalette.cream),
                    ),
                    // Moving marker
                    Positioned(
                      left: markerX,
                      child: Container(
                        key: const Key('tug_marker'),
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: AppPalette.cream,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppPalette.ink, width: 3),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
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
