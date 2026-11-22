import 'dart:math';
import 'package:flutter/material.dart';
import '../catalog/game_catalog.dart';
import '../profile/local_profile.dart';
import '../theme/universe_tokens.dart';
import '../ui/components/game_card_widget.dart';
import '../ui/components/game_detail_sheet.dart';
import '../ui/components/universe_components.dart';

/// The redesigned Home destination of the Social Gaming Universe.
/// Tactile, alive, and personalized. Highlights the signature Wildcard experience,
/// quick multiplayer encounters, continue playing shelf, and friends presence.
class HomeScreenRedesigned extends StatefulWidget {
  final VoidCallback onNavigateToArcade;
  final VoidCallback onNavigateToDiscover;
  final VoidCallback onNavigateToFriends;

  const HomeScreenRedesigned({
    super.key,
    required this.onNavigateToArcade,
    required this.onNavigateToDiscover,
    required this.onNavigateToFriends,
  });

  @override
  State<HomeScreenRedesigned> createState() => _HomeScreenRedesignedState();
}

class _HomeScreenRedesignedState extends State<HomeScreenRedesigned> {
  bool _isGeneratingWildcard = false;

  void _triggerWildcard() async {
    setState(() => _isGeneratingWildcard = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() => _isGeneratingWildcard = false);

    // Select random game or social encounter
    final randomGame = GameCatalog.all[Random().nextInt(GameCatalog.all.length)];
    GameDetailSheet.show(context, randomGame);
  }

  @override
  Widget build(BuildContext context) {
    final profile = LocalProfileStore.current?.profile;
    final username = profile?.nickname ?? 'Player';
    final avatarId = profile?.avatar;
    final avatarEmoji = avatarPresetOf(avatarId)?.emoji ?? '👾';

    return Scaffold(
      backgroundColor: UniverseTokens.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            // 1. Personalized Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('HOMIES UNIVERSE', style: UniverseTokens.labelSmall.copyWith(color: UniverseTokens.accentPrimary)),
                    const SizedBox(height: 2),
                    Text('Hey, $username', style: UniverseTokens.displayHero),
                  ],
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: UniverseTokens.surfaceNested,
                    shape: BoxShape.circle,
                    border: Border.all(color: UniverseTokens.borderStrong),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    avatarEmoji,
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 2. Signature Wildcard Card
            UniverseCard(
              backgroundColor: const Color(0xFF141E18),
              customBorder: Border.all(color: UniverseTokens.accentWildcard.withAlpha(120), width: 1.5),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      BadgePill(
                        text: 'SIGNATURE ENCOUNTER',
                        color: UniverseTokens.accentWildcard.withAlpha(40),
                        textColor: UniverseTokens.accentWildcard,
                      ),
                      const Icon(Icons.flash_on_rounded, color: UniverseTokens.accentWildcard, size: 20),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('The Wildcard', style: UniverseTokens.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Instant serendipity. Tap to launch a random duel, mystery room, or arcade challenge.',
                    style: UniverseTokens.bodyRegular,
                  ),
                  const SizedBox(height: 16),
                  UniverseButton(
                    label: _isGeneratingWildcard ? 'SEARCHING THE UNIVERSE...' : 'TAP FOR WILDCARD',
                    variant: UniverseButtonVariant.wildcard,
                    isFullWidth: true,
                    icon: _isGeneratingWildcard
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                        : const Icon(Icons.casino_rounded, color: Colors.black, size: 20),
                    onPressed: _isGeneratingWildcard ? null : _triggerWildcard,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 3. Quick Multiplayer Encounter Shelf
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('QUICK ENCOUNTERS', style: UniverseTokens.labelSmall),
                GestureDetector(
                  onTap: widget.onNavigateToDiscover,
                  child: Text('VIEW ALL →', style: UniverseTokens.buttonLabel.copyWith(fontSize: 12, color: UniverseTokens.accentPrimary)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: UniverseCard(
                    onTap: widget.onNavigateToDiscover,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('🎭', style: TextStyle(fontSize: 26)),
                        const SizedBox(height: 8),
                        Text('Mystery Room', style: UniverseTokens.titleMedium.copyWith(fontSize: 15)),
                        const SizedBox(height: 2),
                        Text('2–4 anonymous strangers', style: UniverseTokens.bodyRegular.copyWith(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: UniverseCard(
                    onTap: widget.onNavigateToDiscover,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('⚡', style: TextStyle(fontSize: 26)),
                        const SizedBox(height: 8),
                        Text('Duo Encounter', style: UniverseTokens.titleMedium.copyWith(fontSize: 15)),
                        const SizedBox(height: 2),
                        Text('Instant 1-on-1 match', style: UniverseTokens.bodyRegular.copyWith(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // 4. Continue Playing / Featured Shelf
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('ARCADE HIGHLIGHTS', style: UniverseTokens.labelSmall),
                GestureDetector(
                  onTap: widget.onNavigateToArcade,
                  child: Text('EXPLORE ARCADE →', style: UniverseTokens.buttonLabel.copyWith(fontSize: 12, color: UniverseTokens.accentPrimary)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final game in GameCatalog.all.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GameCardWidget(
                  game: game,
                  isCompact: true,
                  onTap: () => GameDetailSheet.show(context, game),
                ),
              ),

            const SizedBox(height: 16),
            // 5. Daily Challenge
            UniverseCard(
              backgroundColor: UniverseTokens.surfaceNested,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: UniverseTokens.accentGold.withAlpha(30),
                      borderRadius: BorderRadius.circular(UniverseTokens.radiusSmall),
                    ),
                    alignment: Alignment.center,
                    child: const Text('🏆', style: TextStyle(fontSize: 22)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('DAILY CHALLENGE', style: UniverseTokens.labelSmall.copyWith(color: UniverseTokens.accentGold)),
                        const SizedBox(height: 2),
                        Text('Win 1 match in Carrom or Bowling', style: UniverseTokens.titleMedium.copyWith(fontSize: 14)),
                        const SizedBox(height: 2),
                        Text('+50 Passport XP · 0/1 Completed', style: UniverseTokens.bodyRegular.copyWith(fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
