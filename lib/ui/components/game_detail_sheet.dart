import 'package:flutter/material.dart';
import '../../catalog/game_catalog.dart';
import '../../profile/local_profile.dart';
import '../../screens/online_game_router.dart';
import '../../screens/online_lobby_screen.dart';
import '../../theme/universe_tokens.dart';
import '../../ui/app_transitions.dart';
import 'universe_components.dart';

/// Modal bottom sheet presenting clean details, rules, and launch mode options.
class GameDetailSheet extends StatelessWidget {
  final GameInfo game;

  const GameDetailSheet({super.key, required this.game});

  bool get _hasOnline => onlineGames.any((g) => g.id == game.id);

  String get _playerBadge => game.minPlayers == game.maxPlayers
      ? (game.maxPlayers == 1 ? '1 Player' : '${game.maxPlayers} Players')
      : '${game.minPlayers}-${game.maxPlayers} Players';

  static void show(BuildContext context, GameInfo game) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => GameDetailSheet(game: game),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: UniverseTokens.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(UniverseTokens.radiusLarge)),
        border: Border(top: BorderSide(color: UniverseTokens.border, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: UniverseTokens.borderStrong,
                borderRadius: BorderRadius.circular(UniverseTokens.radiusPill),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Game Header
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: UniverseTokens.surfaceNested,
                  borderRadius: BorderRadius.circular(UniverseTokens.radiusMedium),
                  border: Border.all(color: UniverseTokens.border),
                ),
                alignment: Alignment.center,
                child: Text(game.emoji, style: const TextStyle(fontSize: 34)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(game.title, style: UniverseTokens.titleLarge),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        BadgePill(text: game.badge),
                        const SizedBox(width: 8),
                        BadgePill(
                          text: _playerBadge,
                        ),
                        const SizedBox(width: 8),
                        BadgePill(text: game.duration),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Description
          Text(
            game.subtitle.replaceAll('\n', ' — '),
            style: UniverseTokens.bodyRegular,
          ),
          const SizedBox(height: 16),
          // Rules Section
          Text('RULES & OBJECTIVE', style: UniverseTokens.labelSmall),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: UniverseTokens.surfaceNested,
              borderRadius: BorderRadius.circular(UniverseTokens.radiusMedium),
              border: Border.all(color: UniverseTokens.border, width: 0.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final rule in game.rules)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• ', style: TextStyle(color: UniverseTokens.accentPrimary, fontWeight: FontWeight.bold)),
                        Expanded(child: Text(rule, style: UniverseTokens.bodyRegular.copyWith(fontSize: 13))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Action Buttons
          UniverseButton(
            label: 'PLAY NOW',
            variant: UniverseButtonVariant.primary,
            isFullWidth: true,
            icon: const Icon(Icons.play_arrow_rounded, color: Colors.white),
            onPressed: () {
              LocalProfileStore.current?.recordRecentGame(game.id);
              Navigator.of(context).pop();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => game.launch()),
              );
            },
          ),
          if (_hasOnline) ...[
            const SizedBox(height: 10),
            UniverseButton(
              key: const Key('sheet_online'),
              label: 'Play online with friends',
              variant: UniverseButtonVariant.secondary,
              isFullWidth: true,
              icon: const Icon(Icons.public_rounded, color: Colors.white),
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  appPageRoute(OnlineLobbyScreen(initialGame: game.id)),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
