import 'package:flutter/material.dart';
import '../ui/app_palette.dart';
import 'snl_colors.dart';
import 'snl_player.dart';

/// Compact sticker-style status card showing a player's token, name,
/// bot/human indicator, and current square on the board.
/// Uses fixed border width and fixed trailing indicator slot so turn changes
/// never cause horizontal or vertical layout shifts.
class SnlPlayerCard extends StatelessWidget {
  final SnlPlayer player;
  final int? playerIndex;
  final bool isCurrentTurn;
  final bool isYou;

  const SnlPlayerCard({
    super.key,
    required this.player,
    this.playerIndex,
    required this.isCurrentTurn,
    this.isYou = false,
  });

  @override
  Widget build(BuildContext context) {
    final primary = player.primaryColor;
    final dark = player.darkColor;

    final String statusText = player.hasWon
        ? 'Winner!'
        : player.position == 0
            ? 'At Start'
            : 'Square ${player.position}';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: isCurrentTurn
            ? Color.lerp(AppPalette.panel, primary, 0.24)
            : AppPalette.panel.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCurrentTurn ? primary : AppPalette.ink,
          width: 2.0,
        ),
        boxShadow: [
          const BoxShadow(color: AppPalette.ink, offset: Offset(0, 2.5)),
          if (isCurrentTurn)
            BoxShadow(
              color: primary.withValues(alpha: 0.32),
              blurRadius: 8,
            ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.3, -0.3),
                radius: 0.9,
                colors: [primary, dark],
              ),
              border: Border.all(
                color: isCurrentTurn ? Colors.white : AppPalette.ink,
                width: 1.8,
              ),
            ),
            child: Center(
              child: player.isBot
                  ? const Icon(
                      Icons.smart_toy_rounded,
                      size: 12,
                      color: Colors.white,
                    )
                  : Text(
                      player.name.isNotEmpty
                          ? player.name[0].toUpperCase()
                          : 'P',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                        height: 1,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isYou && player.name != 'You'
                      ? '${player.name} (You)'
                      : player.name,
                  style: TextStyle(
                    color: isCurrentTurn
                        ? AppPalette.cream
                        : AppPalette.textSecondary,
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    height: 1.15,
                  ),
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                const SizedBox(height: 1),
                Text(
                  statusText,
                  style: TextStyle(
                    color: player.hasWon
                        ? AppPalette.confetti
                        : isCurrentTurn
                            ? Colors.white.withValues(alpha: 0.85)
                            : SnlColors.textSecondary,
                    fontSize: 10,
                    fontWeight:
                        player.hasWon ? FontWeight.w800 : FontWeight.w600,
                    height: 1.15,
                  ),
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 8,
            height: 8,
            child: (isCurrentTurn && !player.hasWon)
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primary,
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
