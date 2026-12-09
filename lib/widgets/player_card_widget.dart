import 'package:flutter/material.dart';
import '../models/player.dart';
import '../theme/ludo_colors.dart';
import '../theme/ludo_theme.dart';

class PlayerCardWidget extends StatelessWidget {
  final Player player;
  final bool isCurrentTurn;

  /// When true, a small "CPU" label is shown next to the player name.
  final bool isCpu;

  const PlayerCardWidget({
    super.key,
    required this.player,
    required this.isCurrentTurn,
    this.isCpu = false,
  });

  @override
  Widget build(BuildContext context) {
    final primary = LudoTheme.getPrimary(player.color);
    final glow = LudoTheme.getGlow(player.color);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isCurrentTurn
            ? primary.withValues(alpha: 0.2)
            : const Color(0xFF1E293B).withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCurrentTurn ? glow : Colors.white12,
          width: 1.8,
        ),
        boxShadow: isCurrentTurn
            ? [
                BoxShadow(
                  color: glow.withValues(alpha: 0.4),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Player color avatar / badge
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.3, -0.35),
                colors: [
                  Color.lerp(primary, Colors.white, 0.35)!,
                  primary,
                  LudoTheme.getDark(player.color),
                ],
              ),
              border: Border.all(
                color: isCurrentTurn ? Colors.white : Colors.white70,
                width: isCurrentTurn ? 2.0 : 1.3,
              ),
              boxShadow: [
                BoxShadow(
                  color: primary.withValues(alpha: isCurrentTurn ? 0.7 : 0.4),
                  blurRadius: isCurrentTurn ? 8 : 4,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      player.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isCurrentTurn
                            ? Colors.white
                            : LudoColors.textSecondary,
                        fontWeight:
                            isCurrentTurn ? FontWeight.bold : FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (isCurrentTurn && !player.hasWon) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(5),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.45),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: const Text(
                        'TURN',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                  if (player.hasWon) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.emoji_events_rounded,
                      color: LudoColors.starGold,
                      size: 14,
                    ),
                  ],
                  // ── CPU badge ──────────────────────────────────────────────
                  if (isCpu) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.blueGrey.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: Colors.blueGrey.withValues(alpha: 0.8),
                          width: 0.8,
                        ),
                      ),
                      child: const Text(
                        'CPU',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              // Token status indicators
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    Container(
                      width: 7,
                      height: 7,
                      margin: EdgeInsets.only(right: i < 3 ? 3 : 5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < player.homeCount
                            ? primary
                            : Colors.white.withValues(alpha: 0.14),
                        border: Border.all(
                          color: i < player.homeCount
                              ? Colors.white.withValues(alpha: 0.9)
                              : Colors.white.withValues(alpha: 0.25),
                          width: 0.8,
                        ),
                      ),
                    ),
                  ],
                  Flexible(
                    child: Text(
                      'Home: ${player.homeCount}/4',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            ),
          ),
        ],
      ),
    );
  }
}
