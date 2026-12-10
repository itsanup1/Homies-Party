import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../network/network.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'online_reactions.dart';
import 'round_game_widgets.dart';

class _OnlineDabModel {
  final int rows;
  final int cols;
  final List<List<int>> hEdges;
  final List<List<int>> vEdges;
  final List<List<int>> boxes;
  final List<int> scores;
  final ({bool horizontal, int row, int col})? lastEdge;

  const _OnlineDabModel({
    required this.rows,
    required this.cols,
    required this.hEdges,
    required this.vEdges,
    required this.boxes,
    required this.scores,
    required this.lastEdge,
  });

  factory _OnlineDabModel.fromServer(Map<String, dynamic> s) {
    final last = s['lastEdge'] as Map?;
    return _OnlineDabModel(
      rows: (s['rows'] as num).toInt(),
      cols: (s['cols'] as num).toInt(),
      hEdges: [
        for (final row in (s['hEdges'] as List))
          [for (final v in (row as List)) (v as num).toInt()],
      ],
      vEdges: [
        for (final row in (s['vEdges'] as List))
          [for (final v in (row as List)) (v as num).toInt()],
      ],
      boxes: [
        for (final row in (s['boxes'] as List))
          [for (final v in (row as List)) (v as num).toInt()],
      ],
      scores: [
        for (final v in (s['scores'] as List)) (v as num).toInt(),
      ],
      lastEdge: last == null
          ? null
          : (
              horizontal: last['horizontal'] == true,
              row: (last['row'] as num).toInt(),
              col: (last['col'] as num).toInt(),
            ),
    );
  }
}

/// Online 2-player Dots & Boxes. The server validates edges, tracks box
/// captures and extra turns, and enforces the 30s turn clock.
class OnlineDotsAndBoxesScreen extends StatefulWidget {
  final Room room;
  final String myUserId;

  /// Injectable for tests; defaults to the live Socket.IO connection.
  final GameSocket? socket;

  const OnlineDotsAndBoxesScreen({
    super.key,
    required this.room,
    required this.myUserId,
    this.socket,
  });

  @override
  State<OnlineDotsAndBoxesScreen> createState() =>
      _OnlineDotsAndBoxesScreenState();
}

class _OnlineDotsAndBoxesScreenState extends State<OnlineDotsAndBoxesScreen> {
  late final OnlineGameSession _session = OnlineGameSession(
    room: widget.room,
    myUserId: widget.myUserId,
    socket: widget.socket ?? SocketService(),
  );

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  String _status(OnlineGameSession s) {
    if (s.winnerId != null) {
      return s.winnerId == s.myUserId
          ? 'You win!'
          : '${s.nameOf(s.winnerId)} wins!';
    }
    if (s.isDraw) return "It's a tie!";
    return s.myTurn ? 'Your turn' : "${s.nameOf(s.currentUserId)}'s turn";
  }

  void _handleTap(
    OnlineGameSession s,
    _OnlineDabModel game,
    Offset localPos,
    Size boardSize,
  ) {
    if (s.isOver || !s.myTurn || s.busy) return;
    const padding = 22.0;
    final usable = min(boardSize.width, boardSize.height) - padding * 2;
    if (usable <= 0) return;
    final step = usable / game.cols;
    final originX = (boardSize.width - game.cols * step) / 2;
    final originY = (boardSize.height - game.rows * step) / 2;

    double bestDist = step * 0.42;
    bool? bestH;
    int bestR = -1;
    int bestC = -1;

    for (var r = 0; r <= game.rows; r++) {
      for (var c = 0; c < game.cols; c++) {
        if (game.hEdges[r][c] != 0) continue;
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

    for (var r = 0; r < game.rows; r++) {
      for (var c = 0; c <= game.cols; c++) {
        if (game.vEdges[r][c] != 0) continue;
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
      s.act({'horizontal': bestH, 'row': bestR, 'col': bestC});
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: ListenableBuilder(
              listenable: _session,
              builder: (context, _) {
                final s = _session;
                final game = _OnlineDabModel.fromServer(s.state);
                final mine = s.indexOf(s.myUserId);
                final p0Id = s.players[0]['userId'] as String?;
                final p1Id = s.players.length > 1
                    ? s.players[1]['userId'] as String?
                    : null;
                final activeIdx = s.state['turn'] as int? ?? 0;

                return Column(
                  children: [
                    Row(
                      children: [
                        const AppBackButton(),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Room ${s.room.code}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.heading,
                          ),
                        ),
                        if (!s.isOver && s.hasTurnTimer) ...[
                          CountdownText(
                            key: const Key('dab_online_timer'),
                            deadlineMs:
                                (s.state['turnDeadline'] as num).toInt(),
                          ),
                          const SizedBox(width: 8),
                        ],
                        OnlineConnectionBanner(session: s),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _ScoreCard(
                            key: const Key('dab_online_p1_score'),
                            label: mine == 0 ? 'You (Pink)' : s.nameOf(p0Id),
                            score: game.scores[0],
                            color: AppPalette.candy,
                            active: !s.isOver && activeIdx == 0,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ScoreCard(
                            key: const Key('dab_online_p2_score'),
                            label: mine == 1 ? 'You (Yellow)' : s.nameOf(p1Id),
                            score: game.scores.length > 1 ? game.scores[1] : 0,
                            color: AppPalette.confetti,
                            active: !s.isOver && activeIdx == 1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _status(s),
                      key: const Key('dab_online_status'),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.heading.copyWith(
                        color: s.isOver
                            ? AppPalette.mint
                            : (activeIdx == 0
                                  ? AppPalette.candy
                                  : AppPalette.confetti),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      mine == 0 ? 'You are pink' : 'You are yellow',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption,
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (ctx, constraints) {
                          final boardSize = Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          );
                          return GestureDetector(
                            key: const Key('dab_online_board'),
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (details) =>
                                _handleTap(s, game, details.localPosition, boardSize),
                            child: CustomPaint(
                              size: boardSize,
                              painter: _OnlineDabPainter(game),
                            ),
                          );
                        },
                      ),
                    ),
                    if (s.error != null)
                      Text(
                        s.error!,
                        key: const Key('dab_online_error'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: AppPalette.danger,
                        ),
                      )
                    else
                      Text(
                        s.myTurn && !s.isOver
                            ? 'Tap between two dots. Completing a box grants another turn!'
                            : 'Waiting for opponent...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption,
                      ),
                    OnlineReactions(session: s),
                    if (s.isOver && s.rematchLabel != null)
                      AppButton(
                        key: const Key('dab_online_rematch'),
                        text: s.rematchLabel!,
                        width: double.infinity,
                        onPressed: s.rematch,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  final String label;
  final int score;
  final Color color;
  final bool active;

  const _ScoreCard({
    super.key,
    required this.label,
    required this.score,
    required this.color,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppPalette.glassSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? color : AppPalette.glassBorder,
          width: 2.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodyBold,
            ),
          ),
          const SizedBox(width: 6),
          Text('$score', style: AppTextStyles.heading),
        ],
      ),
    );
  }
}

class _OnlineDabPainter extends CustomPainter {
  final _OnlineDabModel game;
  _OnlineDabPainter(this.game);

  @override
  void paint(Canvas canvas, Size size) {
    const padding = 22.0;
    final usable = min(size.width, size.height) - padding * 2;
    if (usable <= 0) return;
    final step = usable / game.cols;
    final originX = (size.width - game.cols * step) / 2;
    final originY = (size.height - game.rows * step) / 2;

    // 1. Claimed boxes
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
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(8)),
          Paint()..color = color.withValues(alpha: 0.40),
        );
      }
    }

    // 2. Guide lines & claimed edges
    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    Paint edgePaint(int owner, bool isLast) => Paint()
      ..color = owner == 1 ? AppPalette.candy : AppPalette.confetti
      ..strokeWidth = isLast ? 8 : 6
      ..strokeCap = StrokeCap.round;

    final lastGlow = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;

    for (var r = 0; r <= game.rows; r++) {
      for (var c = 0; c < game.cols; c++) {
        final p1 = Offset(originX + c * step, originY + r * step);
        final p2 = Offset(originX + (c + 1) * step, originY + r * step);
        final owner = game.hEdges[r][c];
        final isLast =
            game.lastEdge?.horizontal == true &&
            game.lastEdge?.row == r &&
            game.lastEdge?.col == c;
        if (isLast && owner != 0) canvas.drawLine(p1, p2, lastGlow);
        canvas.drawLine(
          p1,
          p2,
          owner == 0 ? guidePaint : edgePaint(owner, isLast),
        );
      }
    }

    for (var r = 0; r < game.rows; r++) {
      for (var c = 0; c <= game.cols; c++) {
        final p1 = Offset(originX + c * step, originY + r * step);
        final p2 = Offset(originX + c * step, originY + (r + 1) * step);
        final owner = game.vEdges[r][c];
        final isLast =
            game.lastEdge?.horizontal == false &&
            game.lastEdge?.row == r &&
            game.lastEdge?.col == c;
        if (isLast && owner != 0) canvas.drawLine(p1, p2, lastGlow);
        canvas.drawLine(
          p1,
          p2,
          owner == 0 ? guidePaint : edgePaint(owner, isLast),
        );
      }
    }

    // 3. Dots
    final dotPaint = Paint()..color = AppPalette.cream;
    for (var r = 0; r <= game.rows; r++) {
      for (var c = 0; c <= game.cols; c++) {
        canvas.drawCircle(
          Offset(originX + c * step, originY + r * step),
          6.5,
          dotPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OnlineDabPainter oldDelegate) => true;
}
