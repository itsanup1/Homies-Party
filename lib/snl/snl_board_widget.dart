import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../ui/app_palette.dart';
import 'snl_board_painter.dart';
import 'snl_colors.dart';
import 'snl_config.dart';
import 'snl_game_state.dart';
import 'snl_player.dart';

enum _MoveKind { hop, snake, ladder, enter, snap }

class _TokenAnimState {
  int fromPos;
  int toPos;
  _MoveKind kind;
  final AnimationController controller;

  _TokenAnimState({
    required this.fromPos,
    required this.toPos,
    required this.kind,
    required this.controller,
  });
}

/// The 10×10 Snakes & Ladders board inside a crafted wooden frame, with
/// parabolic hop, snake-curve slide, and ladder-climb token animations.
class SnlBoardWidget extends StatefulWidget {
  final SnlGameState state;

  const SnlBoardWidget({super.key, required this.state});

  @override
  State<SnlBoardWidget> createState() => _SnlBoardWidgetState();
}

class _SnlBoardWidgetState extends State<SnlBoardWidget>
    with TickerProviderStateMixin {
  final List<_TokenAnimState> _anims = [];
  int? _calloutCell;
  String? _calloutText;
  Color _calloutColor = SnlColors.ladderAccent;
  late final AnimationController _calloutCtrl;

  @override
  void initState() {
    super.initState();
    _calloutCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _syncPlayerControllers(widget.state.players, initial: true);
  }

  void _syncPlayerControllers(
    List<SnlPlayer> players, {
    bool initial = false,
  }) {
    if (initial || _anims.length != players.length) {
      for (final a in _anims) {
        a.controller.dispose();
      }
      _anims.clear();
      for (final p in players) {
        _anims.add(
          _TokenAnimState(
            fromPos: p.position,
            toPos: p.position,
            kind: _MoveKind.snap,
            controller: AnimationController(
              vsync: this,
              duration: const Duration(milliseconds: 90),
              value: 1.0,
            ),
          ),
        );
      }
    }
  }

  @override
  void didUpdateWidget(covariant SnlBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final players = widget.state.players;
    final oldPlayers = oldWidget.state.players;

    if (players.length != _anims.length ||
        widget.state.actionSequenceId < oldWidget.state.actionSequenceId) {
      _syncPlayerControllers(players, initial: true);
      _calloutText = null;
      return;
    }

    for (int i = 0; i < players.length; i++) {
      final oldPos = i < oldPlayers.length ? oldPlayers[i].position : 0;
      final newPos = players[i].position;
      if (oldPos == newPos) continue;

      final anim = _anims[i];
      anim.fromPos = oldPos;
      anim.toPos = newPos;

      if (newPos == 0) {
        anim.kind = _MoveKind.snap;
        anim.controller.value = 1.0;
        _calloutText = null;
      } else if (oldPos > 0 && SnlConfig.snakeTail(oldPos) == newPos) {
        anim.kind = _MoveKind.snake;
        anim.controller.duration = const Duration(milliseconds: 520);
        anim.controller.forward(from: 0.0);
        _triggerCallout(newPos, '-${oldPos - newPos}', AppPalette.candy);
      } else if (oldPos > 0 && SnlConfig.ladderTop(oldPos) == newPos) {
        anim.kind = _MoveKind.ladder;
        anim.controller.duration = const Duration(milliseconds: 520);
        anim.controller.forward(from: 0.0);
        _triggerCallout(newPos, '+${newPos - oldPos}', AppPalette.mint);
      } else if (oldPos == 0 && newPos > 0) {
        anim.kind = _MoveKind.enter;
        anim.controller.duration = const Duration(milliseconds: 140);
        anim.controller.forward(from: 0.0);
      } else if (newPos == oldPos + 1) {
        anim.kind = _MoveKind.hop;
        anim.controller.duration = const Duration(milliseconds: 85);
        anim.controller.forward(from: 0.0);
      } else {
        anim.kind = _MoveKind.snap;
        anim.controller.duration = const Duration(milliseconds: 220);
        anim.controller.forward(from: 0.0);
      }
    }
  }

  void _triggerCallout(int cell, String text, Color color) {
    _calloutCell = cell;
    _calloutText = text;
    _calloutColor = color;
    _calloutCtrl.forward(from: 0.0);
  }

  @override
  void dispose() {
    for (final a in _anims) {
      a.controller.dispose();
    }
    _calloutCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.maxWidth < constraints.maxHeight
            ? constraints.maxWidth
            : constraints.maxHeight;
        final framePad = (size * 0.022).clamp(4.0, 8.0);
        const outerBorderWidth = 3.0;
        final innerSize = (size - (framePad + outerBorderWidth) * 2)
            .clamp(40.0, size);

        return Center(
          child: Container(
            width: size,
            height: size,
            padding: EdgeInsets.all(framePad),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  SnlColors.woodFrameInner,
                  SnlColors.woodFrameOuter,
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppPalette.ink, width: outerBorderWidth),
              boxShadow: const [
                BoxShadow(color: AppPalette.ink, offset: Offset(0, 5)),
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 16,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Container(
              width: innerSize,
              height: innerSize,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: SnlColors.woodTrim.withValues(alpha: 0.65),
                  width: 1.5,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  ..._anims.map((a) => a.controller),
                  _calloutCtrl,
                ]),
                builder: (context, _) {
                  return Stack(
                    children: [
                      CustomPaint(
                        size: Size(innerSize, innerSize),
                        painter: const SnlBoardPainter(),
                      ),
                      ..._buildTokens(innerSize),
                      if (_calloutText != null &&
                          _calloutCell != null &&
                          _calloutCtrl.isAnimating)
                        _buildCallout(innerSize),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildTokens(double boardSize) {
    final cellSize = boardSize / 10;
    final players = widget.state.players;

    // Group stationary/resting players by cell so stacked tokens separate cleanly
    final groups = <int, List<int>>{};
    for (int i = 0; i < players.length; i++) {
      final pos = players[i].position;
      if (pos > 0) {
        groups.putIfAbsent(pos, () => []).add(i);
      }
    }

    // Order tokens so the current turn / actively moving token draws on top
    final order = List<int>.generate(players.length, (i) => i);
    order.sort((a, b) {
      final aMoving = a < _anims.length && _anims[a].controller.isAnimating;
      final bMoving = b < _anims.length && _anims[b].controller.isAnimating;
      if (aMoving != bMoving) return aMoving ? 1 : -1;
      final aCurrent = a == widget.state.currentPlayerIndex;
      final bCurrent = b == widget.state.currentPlayerIndex;
      if (aCurrent != bCurrent) return aCurrent ? 1 : -1;
      return a.compareTo(b);
    });

    final widgets = <Widget>[];
    for (final i in order) {
      final player = players[i];
      if (player.position == 0) continue;

      final anim = i < _anims.length ? _anims[i] : null;
      final t = anim?.controller.value ?? 1.0;
      final isAnimating = anim != null && anim.controller.isAnimating;
      final isCurrentTurn =
          i == widget.state.currentPlayerIndex && !widget.state.isGameOver;

      final groupForCell = groups[player.position] ?? [i];
      final indexInGroup = groupForCell.indexOf(i);
      final groupSize = groupForCell.length;

      final double tokenSize =
          (groupSize == 1 || isAnimating) ? cellSize * 0.62 : cellSize * 0.44;

      final Offset center = _evaluateTokenCenter(
        playerIndex: i,
        pos: player.position,
        anim: anim,
        t: t,
        cellSize: cellSize,
        indexInGroup: indexInGroup,
        groupSize: groupSize,
      );

      double scale = 1.0;
      double liftY = 0.0;
      if (isAnimating && anim.kind == _MoveKind.hop) {
        final arc = math.sin(t * math.pi);
        liftY = -arc * cellSize * 0.28;
        scale = 1.0 + arc * 0.16;
      } else if (isAnimating && anim.kind == _MoveKind.enter) {
        final arc = math.sin(t * math.pi);
        liftY = -arc * cellSize * 0.22;
        scale = 0.75 + 0.25 * t + arc * 0.12;
      } else if (isAnimating && anim.kind == _MoveKind.ladder) {
        scale = 1.08;
      } else if (isAnimating && anim.kind == _MoveKind.snake) {
        scale = 0.94 + 0.08 * math.sin(t * math.pi * 4).abs();
      }

      widgets.add(
        Positioned(
          key: ValueKey('snl_token_$i'),
          left: center.dx - tokenSize / 2,
          top: center.dy - tokenSize / 2 + liftY,
          child: Transform.scale(
            scale: scale,
            child: _buildTokenWidget(
              player,
              tokenSize,
              isCurrentTurn: isCurrentTurn,
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  Offset _evaluateTokenCenter({
    required int playerIndex,
    required int pos,
    required _TokenAnimState? anim,
    required double t,
    required double cellSize,
    required int indexInGroup,
    required int groupSize,
  }) {
    if (anim != null && anim.controller.isAnimating) {
      final eased = Curves.easeInOut.transform(t);
      if (anim.kind == _MoveKind.snake) {
        return snlSnakePoint(anim.fromPos, anim.toPos, eased, cellSize, cellSize);
      }
      if (anim.kind == _MoveKind.ladder) {
        final pt =
            snlLadderPoint(anim.fromPos, anim.toPos, eased, cellSize, cellSize);
        final sway = math.sin(t * math.pi * 6) * cellSize * 0.05;
        return pt.translate(sway, 0);
      }
      if (anim.kind == _MoveKind.enter) {
        final start = Offset(-cellSize * 0.25, 9.5 * cellSize);
        final end = _restingCellCenter(pos, cellSize, indexInGroup, groupSize);
        return Offset.lerp(start, end, Curves.easeOut.transform(t))!;
      }
      if (anim.fromPos > 0) {
        final start = snlCellCenter(anim.fromPos, cellSize, cellSize);
        final end = _restingCellCenter(pos, cellSize, indexInGroup, groupSize);
        return Offset.lerp(start, end, Curves.easeOut.transform(t))!;
      }
    }

    return _restingCellCenter(pos, cellSize, indexInGroup, groupSize);
  }

  Offset _restingCellCenter(
    int cell,
    double cellSize,
    int indexInGroup,
    int groupSize,
  ) {
    final base = snlCellCenter(cell, cellSize, cellSize);
    if (groupSize <= 1) return base;
    if (groupSize == 2) {
      return indexInGroup == 0
          ? base.translate(-cellSize * 0.18, -cellSize * 0.12)
          : base.translate(cellSize * 0.18, cellSize * 0.14);
    }
    const shifts = [
      Offset(-0.19, -0.17),
      Offset(0.19, -0.17),
      Offset(-0.19, 0.17),
      Offset(0.19, 0.17),
    ];
    final shift = shifts[indexInGroup % 4];
    return base.translate(shift.dx * cellSize, shift.dy * cellSize);
  }

  Widget _buildCallout(double boardSize) {
    final cellSize = boardSize / 10;
    final pt = snlCellCenter(_calloutCell!, cellSize, cellSize);
    final t = _calloutCtrl.value;
    final opacity = (1.0 - ((t - 0.55) / 0.45).clamp(0.0, 1.0));
    final dy = -t * cellSize * 0.75;

    return Positioned(
      left: (pt.dx - 24).clamp(4.0, boardSize - 52),
      top: (pt.dy - 28 + dy).clamp(4.0, boardSize - 32),
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: _calloutColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppPalette.ink, width: 2),
              boxShadow: const [
                BoxShadow(color: AppPalette.ink, offset: Offset(0, 2)),
              ],
            ),
            child: Text(
              _calloutText!,
              style: const TextStyle(
                color: AppPalette.ink,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTokenWidget(
    SnlPlayer player,
    double size, {
    required bool isCurrentTurn,
  }) {
    final primary = player.primaryColor;
    final dark = player.darkColor;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppPalette.ink.withValues(alpha: 0.55),
            offset: const Offset(0, 2.2),
            blurRadius: 1.5,
          ),
          if (isCurrentTurn)
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.75),
              blurRadius: 6,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer ink-outlined tactile disc
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isCurrentTurn ? Colors.white : AppPalette.ink,
                width: size * 0.11,
              ),
              gradient: RadialGradient(
                center: const Alignment(-0.3, -0.35),
                radius: 0.9,
                colors: [primary, dark],
              ),
            ),
          ),
          // Inner emblem ring
          Container(
            width: size * 0.52,
            height: size * 0.52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.92),
              border: Border.all(color: dark, width: size * 0.04),
            ),
            child: Center(
              child: Text(
                player.name.isNotEmpty ? player.name[0].toUpperCase() : '',
                style: TextStyle(
                  color: dark,
                  fontWeight: FontWeight.w900,
                  fontSize: size * 0.28,
                  height: 1,
                ),
              ),
            ),
          ),
          // Specular highlight
          Positioned(
            top: size * 0.11,
            left: size * 0.18,
            child: Container(
              width: size * 0.26,
              height: size * 0.11,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.48),
                borderRadius: BorderRadius.all(
                  Radius.elliptical(size * 0.26, size * 0.11),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
