import 'package:flutter/material.dart';
import '../catalog/game_catalog.dart';
import '../theme/universe_tokens.dart';
import '../ui/components/game_detail_sheet.dart';
import '../ui/components/universe_components.dart';

/// The Discover Social Universe: Experience-based discovery, Mystery Rooms,
/// social intentions, and thematic conversation spaces.
class DiscoverScreenRedesigned extends StatefulWidget {
  const DiscoverScreenRedesigned({super.key});

  @override
  State<DiscoverScreenRedesigned> createState() => _DiscoverScreenRedesignedState();
}

class _DiscoverScreenRedesignedState extends State<DiscoverScreenRedesigned> {
  String _selectedIntention = 'I want to play something';
  bool _isMatching = false;

  void _startEncounter(String encounterType) async {
    setState(() => _isMatching = true);
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    setState(() => _isMatching = false);

    // Launch Would You Rather secret voting or a random party duel
    final wyrGame = GameCatalog.all.firstWhere((g) => g.id == 'wyr', orElse: () => GameCatalog.all.first);
    GameDetailSheet.show(context, wyrGame);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UniverseTokens.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            Text('SOCIAL DISCOVERY', style: UniverseTokens.labelSmall.copyWith(color: UniverseTokens.accentParty)),
            const SizedBox(height: 2),
            Text('Discover', style: UniverseTokens.displayHero),
            const SizedBox(height: 4),
            Text('Meet gaming buddies, join anonymous mystery rooms, or find groups.', style: UniverseTokens.bodyRegular),
            const SizedBox(height: 20),

            // 1. Make New Friends (Intention Selector)
            UniverseCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      BadgePill(text: 'MAKE NEW FRIENDS', color: UniverseTokens.accentPrimary.withAlpha(40), textColor: UniverseTokens.accentPrimary),
                      const Icon(Icons.people_alt_rounded, color: UniverseTokens.accentPrimary, size: 20),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('What are you looking for right now?', style: UniverseTokens.titleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final intent in [
                        'I want to play something',
                        'I want to meet someone new',
                        'I want to talk',
                        'Surprise me',
                      ])
                        GestureDetector(
                          onTap: () => setState(() => _selectedIntention = intent),
                          child: BadgePill(
                            text: intent,
                            color: _selectedIntention == intent ? UniverseTokens.accentPrimary : UniverseTokens.surfaceNested,
                            textColor: _selectedIntention == intent ? Colors.white : UniverseTokens.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  UniverseButton(
                    label: _isMatching ? 'SEARCHING COMPATIBLE DUO...' : 'FIND SOMEONE TO PLAY',
                    variant: UniverseButtonVariant.primary,
                    isFullWidth: true,
                    onPressed: _isMatching ? null : () => _startEncounter('duo'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 2. Mystery Rooms (Signature Experience)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('MYSTERY ROOMS (ANONYMOUS)', style: UniverseTokens.labelSmall),
                BadgePill(text: 'TEMPORARY ALIAS', color: UniverseTokens.accentGold.withAlpha(40), textColor: UniverseTokens.accentGold),
              ],
            ),
            const SizedBox(height: 12),
            _buildMysteryRoomCard(
              title: '2 AM Club',
              description: 'Late night anonymous thoughts, chill prompts, and mellow games.',
              emoji: '🌙',
              activeCount: '48 online',
            ),
            const SizedBox(height: 10),
            _buildMysteryRoomCard(
              title: 'Hot Takes Only',
              description: 'Vote on controversial gaming and culture opinions in secret.',
              emoji: '🔥',
              activeCount: '124 voting',
            ),
            const SizedBox(height: 10),
            _buildMysteryRoomCard(
              title: 'Childhood.exe',
              description: 'Nostalgia trivia, retro games, and forgotten memory prompts.',
              emoji: '💾',
              activeCount: '32 playing',
            ),
            const SizedBox(height: 24),

            // 3. Conversation Rooms
            Text('CONVERSATION ROOMS', style: UniverseTokens.labelSmall),
            const SizedBox(height: 12),
            UniverseCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: UniverseTokens.surfaceNested,
                      borderRadius: BorderRadius.circular(UniverseTokens.radiusSmall),
                    ),
                    alignment: Alignment.center,
                    child: const Text('💬', style: TextStyle(fontSize: 22)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('The Chill Lounge', style: UniverseTokens.titleMedium.copyWith(fontSize: 15)),
                        const SizedBox(height: 2),
                        Text('Text-only moderated casual hangout space', style: UniverseTokens.bodyRegular.copyWith(fontSize: 12)),
                      ],
                    ),
                  ),
                  UniverseButton(
                    label: 'JOIN',
                    variant: UniverseButtonVariant.secondary,
                    height: 36,
                    onPressed: () => _startEncounter('lounge'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMysteryRoomCard({
    required String title,
    required String description,
    required String emoji,
    required String activeCount,
  }) {
    return UniverseCard(
      onTap: () => _startEncounter(title),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
            child: Text(emoji, style: const TextStyle(fontSize: 24)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(title, style: UniverseTokens.titleMedium.copyWith(fontSize: 15)),
                    BadgePill(text: activeCount, color: UniverseTokens.canvas),
                  ],
                ),
                const SizedBox(height: 4),
                Text(description, style: UniverseTokens.bodyRegular.copyWith(fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
