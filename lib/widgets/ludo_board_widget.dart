import 'package:flutter/material.dart';
import '../models/board_coordinate.dart';
import '../models/board_path.dart';
import '../models/game_state.dart';
import '../models/player_color.dart';
import '../models/token.dart';
import '../theme/ludo_colors.dart';
import 'base_quadrant_widget.dart';
import 'board_cell_widget.dart';
import 'center_home_widget.dart';
import 'token_widget.dart';

class LudoBoardWidget extends StatelessWidget {
  final GameState state;
  final ValueChanged<Token> onTokenTap;

  const LudoBoardWidget({
    super.key,
    required this.state,
    required this.onTokenTap,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSize = constraints.maxWidth < constraints.maxHeight
            ? constraints.maxWidth
            : constraints.maxHeight;
        const borderWidth = 2.5;
        final gridSize = (boardSize - borderWidth * 2).clamp(0.0, boardSize);
        final cellSize = gridSize / 15.0;

        return Center(
          child: Container(
            width: boardSize,
            height: boardSize,
            decoration: BoxDecoration(
              color: LudoColors.boardBackground,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: LudoColors.boardBorder,
                width: borderWidth,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.48),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: const Color(0xFFFDE68A).withValues(alpha: 0.16),
                  blurRadius: 4,
                  spreadRadius: 1,
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // 1. Board Background Structure (Base Quadrants, Arms, Center)
                _buildBoardGrid(cellSize),

                // 2. Center Home
                Positioned(
                  left: 6 * cellSize,
                  top: 6 * cellSize,
                  child: CenterHomeWidget(size: 3 * cellSize),
                ),

                // 3. Tokens Layer
                ..._buildTokens(cellSize),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBoardGrid(double cellSize) {
    final activeColors = state.players.map((p) => p.color).toSet();
    final turnColor = state.isGameOver ? null : state.currentPlayer.color;

    return Stack(
      children: [
        // 4 Base Quadrants (6x6 each)
        // Red: Top-Left
        Positioned(
          left: 0,
          top: 0,
          child: BaseQuadrantWidget(
            color: PlayerColor.red,
            size: 6 * cellSize,
            isActive: activeColors.contains(PlayerColor.red),
            isCurrentTurn: turnColor == PlayerColor.red,
          ),
        ),
        // Green: Top-Right
        Positioned(
          left: 9 * cellSize,
          top: 0,
          child: BaseQuadrantWidget(
            color: PlayerColor.green,
            size: 6 * cellSize,
            isActive: activeColors.contains(PlayerColor.green),
            isCurrentTurn: turnColor == PlayerColor.green,
          ),
        ),
        // Yellow: Bottom-Right
        Positioned(
          left: 9 * cellSize,
          top: 9 * cellSize,
          child: BaseQuadrantWidget(
            color: PlayerColor.yellow,
            size: 6 * cellSize,
            isActive: activeColors.contains(PlayerColor.yellow),
            isCurrentTurn: turnColor == PlayerColor.yellow,
          ),
        ),
        // Blue: Bottom-Left
        Positioned(
          left: 0,
          top: 9 * cellSize,
          child: BaseQuadrantWidget(
            color: PlayerColor.blue,
            size: 6 * cellSize,
            isActive: activeColors.contains(PlayerColor.blue),
            isCurrentTurn: turnColor == PlayerColor.blue,
          ),
        ),

        // Path arms cells (15x15 minus base corners and center)
        // Top arm: rows 0..5, cols 6..8
        for (int r = 0; r <= 5; r++)
          for (int c = 6; c <= 8; c++)
            _buildPositionedCell(r, c, cellSize),

        // Bottom arm: rows 9..14, cols 6..8
        for (int r = 9; r <= 14; r++)
          for (int c = 6; c <= 8; c++)
            _buildPositionedCell(r, c, cellSize),

        // Left arm: rows 6..8, cols 0..5
        for (int r = 6; r <= 8; r++)
          for (int c = 0; c <= 5; c++)
            _buildPositionedCell(r, c, cellSize),

        // Right arm: rows 6..8, cols 9..14
        for (int r = 6; r <= 8; r++)
          for (int c = 9; c <= 14; c++)
            _buildPositionedCell(r, c, cellSize),
      ],
    );
  }

  Widget _buildPositionedCell(int row, int col, double cellSize) {
    return Positioned(
      left: col * cellSize,
      top: row * cellSize,
      child: BoardCellWidget(
        coord: BoardCoordinate(row, col),
        size: cellSize,
      ),
    );
  }

  static const Map<PlayerColor, List<(double, double)>> _homeCenters = {
    // Symmetric 3+1 triangle centers (col, row) strictly inside each colored
    // home triangle and clear of the center trophy medallion.
    PlayerColor.red: [
      (6.28, 6.88),
      (6.28, 7.50),
      (6.28, 8.12),
      (6.78, 7.50),
    ],
    PlayerColor.green: [
      (6.88, 6.28),
      (7.50, 6.28),
      (8.12, 6.28),
      (7.50, 6.78),
    ],
    PlayerColor.yellow: [
      (8.72, 6.88),
      (8.72, 7.50),
      (8.72, 8.12),
      (8.22, 7.50),
    ],
    PlayerColor.blue: [
      (6.88, 8.72),
      (7.50, 8.72),
      (8.12, 8.72),
      (7.50, 8.22),
    ],
  };

  List<Widget> _buildTokens(double cellSize) {
    final normalWidgets = <Widget>[];
    final movableWidgets = <Widget>[];

    // Group active track tokens by coordinate to handle stacking
    final trackGroups = <BoardCoordinate, List<Token>>{};
    for (final player in state.players) {
      for (final token in player.tokens) {
        if (token.isOnTrack) {
          final coord = BoardPath.getCoordinate(player.color, token.stepCount);
          trackGroups.putIfAbsent(coord, () => []).add(token);
        }
      }
    }

    for (final player in state.players) {
      for (final token in player.tokens) {
        final isMovable = state.canSelectToken &&
            player.color == state.currentPlayer.color &&
            state.movableTokenIds.contains(token.id);

        double rowPos;
        double colPos;
        double tokenRatio = 0.80;

        if (token.isInBase) {
          final baseCoords = BoardPath.getBaseSlotCoordinates(player.color);
          final slot = baseCoords[token.baseSlotIndex];
          rowPos = slot.$1;
          colPos = slot.$2;
          tokenRatio = 0.72;
        } else if (token.isHome) {
          tokenRatio = 0.44;
          final center = _homeCenters[player.color]![token.id % 4];
          colPos = center.$1 - tokenRatio / 2;
          rowPos = center.$2 - tokenRatio / 2;
        } else {
          // On track or home stretch
          final coord = BoardPath.getCoordinate(player.color, token.stepCount);
          final group = trackGroups[coord] ?? [token];

          if (group.length == 1) {
            tokenRatio = 0.80;
            rowPos = coord.row + (1.0 - tokenRatio) / 2;
            colPos = coord.col + (1.0 - tokenRatio) / 2;
          } else {
            // Stacked tokens on same cell: arrange in mini offsets
            final indexInGroup = group.indexOf(token);
            tokenRatio = 0.50;
            final offset = _getStackedOffset(indexInGroup, group.length);
            rowPos = coord.row + offset.dy;
            colPos = coord.col + offset.dx;
          }
        }

        final widget = AnimatedPositioned(
          key: ValueKey('token_${player.color}_${token.id}'),
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutCubic,
          left: colPos * cellSize,
          top: rowPos * cellSize,
          child: TokenWidget(
            color: player.color,
            tokenId: token.id,
            size: tokenRatio * cellSize,
            isMovable: isMovable,
            isHome: token.isHome,
            onTap: isMovable ? () => onTokenTap(token) : null,
          ),
        );
        if (isMovable) {
          movableWidgets.add(widget);
        } else {
          normalWidgets.add(widget);
        }
      }
    }

    // Draw selectable tokens last so they always sit cleanly above neighbors.
    return [...normalWidgets, ...movableWidgets];
  }

  Offset _getStackedOffset(int index, int total) {
    if (total == 2) {
      return index == 0
          ? const Offset(0.05, 0.05)
          : const Offset(0.45, 0.45);
    }
    // 3 or 4 tokens: 2x2 grid strictly inside [0..1] for tokenRatio=0.50
    switch (index % 4) {
      case 0:
        return const Offset(0.03, 0.03);
      case 1:
        return const Offset(0.47, 0.03);
      case 2:
        return const Offset(0.03, 0.47);
      case 3:
      default:
        return const Offset(0.47, 0.47);
    }
  }
}
