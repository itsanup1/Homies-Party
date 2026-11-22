import 'package:flutter/material.dart';
import '../../catalog/game_catalog.dart';
import '../../theme/universe_tokens.dart';
import 'universe_components.dart';

/// Browsing card for games in the Arcade and Home feeds.
class GameCardWidget extends StatelessWidget {
  final GameInfo game;
  final VoidCallback onTap;
  final bool isCompact;

  const GameCardWidget({
    super.key,
    required this.game,
    required this.onTap,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isCompact) {
      return UniverseCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: UniverseTokens.surfaceNested,
                borderRadius: BorderRadius.circular(UniverseTokens.radiusSmall),
                border: Border.all(color: UniverseTokens.border, width: 0.5),
              ),
              alignment: Alignment.center,
              child: Text(game.emoji, style: const TextStyle(fontSize: 24)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(game.title, style: UniverseTokens.titleMedium.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                    '${game.minPlayers == game.maxPlayers ? game.minPlayers : "${game.minPlayers}-${game.maxPlayers}"} Players · ${game.duration}',
                    style: UniverseTokens.bodyRegular.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: UniverseTokens.textTertiary),
          ],
        ),
      );
    }

    return UniverseCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header / Thumbnail Area
          Container(
            height: 110,
            width: double.infinity,
            decoration: BoxDecoration(
              color: UniverseTokens.surfaceNested,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(UniverseTokens.radiusMedium)),
            ),
            child: Stack(
              children: [
                Center(
                  child: Text(
                    game.emoji,
                    style: const TextStyle(fontSize: 48),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: BadgePill(text: game.badge),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: BadgePill(
                    text: game.minPlayers == game.maxPlayers
                        ? '${game.minPlayers}P'
                        : '${game.minPlayers}-${game.maxPlayers}P',
                    color: UniverseTokens.canvas.withAlpha(180),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(game.title, style: UniverseTokens.titleMedium),
                const SizedBox(height: 4),
                Text(
                  game.subtitle.replaceAll('\n', ' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: UniverseTokens.bodyRegular.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      game.duration,
                      style: UniverseTokens.labelSmall.copyWith(color: UniverseTokens.textSecondary),
                    ),
                    Text(
                      'PLAY →',
                      style: UniverseTokens.buttonLabel.copyWith(
                        color: UniverseTokens.accentPrimary,
                        fontSize: 13,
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
