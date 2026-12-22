import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/sound_service.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'dots_and_boxes_logic.dart';

/// Classic 2-player local pass-and-play Dots and Boxes.
class DotsAndBoxesScreen extends StatefulWidget {
  final DotsAndBoxesGame? game;
  const DotsAndBoxesScreen({super.key, this.game});

  @override
  State<DotsAndBoxesScreen> createState() => _DotsAndBoxesScreenState();
}

class _DotsAndBoxesScreenState extends State<DotsAndBoxesScreen> {
  late final DotsAndBoxesGame _game = widget.game ?? DotsAndBoxesGame();

  @override
  void initState() {
    super.initState();
    SoundService.instance.preloadGame('dots');
  }

  @override
  void dispose() {
    SoundService.instance.stopAll();
    super.dispose();
  }

  String get _status {
    if (_game.isOver) {
      if (_game.isTie) return "It's a tie!";
      return _game.winner == 1 ? 'Pink wins!' : 'Yellow wins!';
    }
    return _game.current == 1 ? "Pink's turn" : "Yellow's turn";
  }

  void _handleTap(Offset localPos, Size boardSize) {
    if (_game.isOver) return;
    final padding = 24.0;
    final usable = min(boardSize.width, boardSize.height) - padding * 2;
    if (usable <= 0) return;
    final step = usable / _game.cols;
    final originX = (boardSize.width - _game.cols * step) / 2;
    final originY = (boardSize.height - _game.rows * step) / 2;

    double bestDist = step * 0.42;
    bool? bestH;
    int bestR = -1;
    int bestC = -1;

    // Check horizontal edges
    for (var r = 0; r <= _game.rows; r++) {
      for (var c = 0; c < _game.cols; c++) {
        if (_game.hEdges[r][c] != 0) continue;
        final cx = originX + (c + 0.5) * step;
        final cy = originY + r * step;
        final d = (localPos - Offset(cx, cy)).distance;
        if (d < bestDist) {
          bestDist = d;
          bestH = true;
          bestR = r;
          bestC = c;
        }
      }
    }

    // Check vertical edges
    for (var r = 0; r < _game.rows; r++) {
      for (var c = 0; c <= _game.cols; c++) {
        if (_game.vEdges[r][c] != 0) continue;
        final cx = originX + c * step;
        final cy = originY + (r + 0.5) * step;
        final d = (localPos - Offset(cx, cy)).distance;
        if (d < bestDist) {
          bestDist = d;
          bestH = false;
          bestR = r;
          bestC = c;
        }
      }
    }

    if (bestH != null) {
      HapticFeedback.selectionClick();
      final prevP1 = _game.p1Score;
      final prevP2 = _game.p2Score;
      setState(() {
        _game.claimEdge(horizontal: bestH!, row: bestR, col: bestC);
      });
      if (_game.isOver) {
        SoundService.instance.play(_game.isTie ? 'dots_lose' : 'dots_win');
      } else if (_game.p1Score > prevP1) {
        SoundService.instance.play('dots_box_p1');
      } else if (_game.p2Score > prevP2) {
        SoundService.instance.play('dots_box_p2');
      } else {
        SoundService.instance.playVariant('dots_pop', 4);
      }
    }
  }

  void _restart() {
    SoundService.instance.play('dots_start');
    setState(() => _game.restart());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppPalette.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    const AppBackButton(),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Dots & Boxes',
                        style: AppTextStyles.title,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      key: const Key('dab_restart'),
                      tooltip: 'Restart',
                      onPressed: _restart,
                      icon: const Icon(Icons.refresh_rounded, color: AppPalette.cream),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: _playerCard(
                        'Pink',
                        _game.p1Score,
                        AppPalette.candy,
                        !_game.isOver && _game.current == 1,
                        const Key('dab_p1_score'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _playerCard(
                        'Yellow',
                        _game.p2Score,
                        AppPalette.confetti,
                        !_game.isOver && _game.current == 2,
                        const Key('dab_p2_score'),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  _status,
                  key: const Key('dab_status'),
                  style: AppTextStyles.heading.copyWith(
                    color: _game.isOver
                        ? AppPalette.mint
                        : (_game.current == 1 ? AppPalette.candy : AppPalette.confetti),
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (ctx, constraints) {
                    final boardSize = Size(constraints.maxWidth, constraints.maxHeight);
                    return GestureDetector(
                      key: const Key('dab_board'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) => _handleTap(details.localPosition, boardSize),
                      child: CustomPaint(
                        size: boardSize,
                        painter: _DotsAndBoxesPainter(_game),
                      ),
                    );
                  },
                ),
              ),
              if (_game.isOver)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          key: const Key('dab_play_again'),
                          text: 'Play Again',
                          onPressed: _restart,
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Exit'),
                      ),
                    ],
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Tap between two dots to draw a line. Complete a box for an extra turn!',
                    style: AppTextStyles.caption,
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _playerCard(String name, int score, Color color, bool active, Key key) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppPalette.glassSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? color : AppPalette.glassBorder,
          width: active ? 2.5 : 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(name, style: AppTextStyles.bodyBold),
            ],
          ),
          Text('$score', key: key, style: AppTextStyles.heading),
        ],
      ),
    );
  }
}

class _DotsAndBoxesPainter extends CustomPainter {
  final DotsAndBoxesGame game;
  _DotsAndBoxesPainter(this.game);

  @override
  void paint(Canvas canvas, Size size) {
    const padding = 24.0;
    final usable = min(size.width, size.height) - padding * 2;
    if (usable <= 0) return;
    final step = usable / game.cols;
    final originX = (size.width - game.cols * step) / 2;
    final originY = (size.height - game.rows * step) / 2;

    // 0. Subtle board backdrop card
    final boardRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(originX - 16, originY - 16, game.cols * step + 32, game.rows * step + 32),
      const Radius.circular(20),
    );
    canvas.drawRRect(
      boardRect,
      Paint()..color = AppPalette.backgroundElevated.withValues(alpha: 0.72),
    );
    canvas.drawRRect(
      boardRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 1. Filled boxes with gradient + badge center
    for (var r = 0; r < game.rows; r++) {
      for (var c = 0; c < game.cols; c++) {
        final owner = game.boxes[r][c];
        if (owner == 0) continue;
        final color = owner == 1 ? AppPalette.candy : AppPalette.confetti;
        final rect = Rect.fromLTWH(
          originX + c * step + 5,
          originY + r * step + 5,
          step - 10,
          step - 10,
        );
        final rr = RRect.fromRectAndRadius(rect, const Radius.circular(10));
        canvas.drawRRect(
          rr,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0.28)],
            ).createShader(rect),
        );
        canvas.drawRRect(
          rr,
          Paint()
            ..color = color.withValues(alpha: 0.65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        canvas.drawCircle(rect.center, step * 0.14, Paint()..color = color.withValues(alpha: 0.85));
      }
    }

    // 2. Guide lines & claimed edges
    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    void drawClaimedEdge(Offset a, Offset b, int owner) {
      final c = owner == 1 ? AppPalette.candy : AppPalette.confetti;
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = c.withValues(alpha: 0.32)
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = c
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
    }

    for (var r = 0; r <= game.rows; r++) {
      for (var c = 0; c < game.cols; c++) {
        final p1 = Offset(originX + c * step, originY + r * step);
        final p2 = Offset(originX + (c + 1) * step, originY + r * step);
        final owner = game.hEdges[r][c];
        if (owner == 0) {
          canvas.drawLine(p1, p2, guidePaint);
        } else {
          drawClaimedEdge(p1, p2, owner);
        }
      }
    }

    for (var r = 0; r < game.rows; r++) {
      for (var c = 0; c <= game.cols; c++) {
        final p1 = Offset(originX + c * step, originY + r * step);
        final p2 = Offset(originX + c * step, originY + (r + 1) * step);
        final owner = game.vEdges[r][c];
        if (owner == 0) {
          canvas.drawLine(p1, p2, guidePaint);
        } else {
          drawClaimedEdge(p1, p2, owner);
        }
      }
    }

    // 3. 3D Peg Dots
    final dotShadow = Paint()..color = Colors.black.withValues(alpha: 0.45);
    final dotPaint = Paint()..color = AppPalette.cream;
    final dotSpec = Paint()..color = Colors.white;
    for (var r = 0; r <= game.rows; r++) {
      for (var c = 0; c <= game.cols; c++) {
        final pt = Offset(originX + c * step, originY + r * step);
        canvas.drawCircle(pt + const Offset(0, 2), 7.2, dotShadow);
        canvas.drawCircle(pt, 6.8, dotPaint);
        canvas.drawCircle(pt + const Offset(-1.8, -1.8), 2.0, dotSpec);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotsAndBoxesPainter oldDelegate) => true;
}
