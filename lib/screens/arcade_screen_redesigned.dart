import 'package:flutter/material.dart';
import '../catalog/game_catalog.dart';
import '../theme/universe_tokens.dart';
import '../ui/components/game_card_widget.dart';
import '../ui/components/game_detail_sheet.dart';
import '../ui/components/universe_components.dart';

enum ArcadeSection { multiplayer, rewind }

/// The unified Arcade destination of the Social Gaming Universe.
/// Segregated cleanly into Multiplayer Arcade and Rewind (Nostalgia Arcade).
class ArcadeScreenRedesigned extends StatefulWidget {
  const ArcadeScreenRedesigned({super.key});

  @override
  State<ArcadeScreenRedesigned> createState() => _ArcadeScreenRedesignedState();
}

class _ArcadeScreenRedesignedState extends State<ArcadeScreenRedesigned> {
  ArcadeSection _section = ArcadeSection.multiplayer;
  String _activeFilter = 'All';

  @override
  Widget build(BuildContext context) {
    // Partition games into Multiplayer vs Rewind
    final rewindGameIds = {'bounce', 'pen_fight', 'connect4'};
    
    final currentGames = GameCatalog.all.where((g) {
      if (_section == ArcadeSection.rewind) {
        return rewindGameIds.contains(g.id);
      } else {
        return !rewindGameIds.contains(g.id) || g.maxPlayers > 1;
      }
    }).where((g) {
      if (_activeFilter == '2-Player') return g.maxPlayers == 2;
      if (_activeFilter == '3-4 Player') return g.maxPlayers >= 3;
      if (_activeFilter == 'vs CPU') return g.hasComputerMode;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: UniverseTokens.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Section Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('GAME UNIVERSE', style: UniverseTokens.labelSmall.copyWith(color: UniverseTokens.accentPrimary)),
                  const SizedBox(height: 2),
                  Text('Arcade', style: UniverseTokens.displayHero),
                  const SizedBox(height: 14),
                  // Segmented Switcher
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: UniverseTokens.surface,
                      borderRadius: BorderRadius.circular(UniverseTokens.radiusMedium),
                      border: Border.all(color: UniverseTokens.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _section = ArcadeSection.multiplayer),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: _section == ArcadeSection.multiplayer
                                    ? UniverseTokens.accentPrimary
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(UniverseTokens.radiusSmall),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'MULTIPLAYER ARCADE',
                                style: UniverseTokens.labelSmall.copyWith(
                                  color: _section == ArcadeSection.multiplayer
                                      ? Colors.white
                                      : UniverseTokens.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _section = ArcadeSection.rewind),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: _section == ArcadeSection.rewind
                                    ? UniverseTokens.accentRetro
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(UniverseTokens.radiusSmall),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'REWIND NOSTALGIA',
                                style: UniverseTokens.labelSmall.copyWith(
                                  color: _section == ArcadeSection.rewind
                                      ? Colors.black
                                      : UniverseTokens.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final filter in ['All', '2-Player', '3-4 Player', 'vs CPU'])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: GestureDetector(
                              onTap: () => setState(() => _activeFilter = filter),
                              child: BadgePill(
                                text: filter,
                                color: _activeFilter == filter
                                    ? UniverseTokens.accentPrimary.withAlpha(50)
                                    : UniverseTokens.surface,
                                textColor: _activeFilter == filter
                                    ? Colors.white
                                    : UniverseTokens.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Games Grid / List
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                itemCount: currentGames.length,
                itemBuilder: (context, index) {
                  final game = currentGames[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: GameCardWidget(
                      game: game,
                      onTap: () => GameDetailSheet.show(context, game),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
