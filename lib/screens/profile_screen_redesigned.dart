import 'package:flutter/material.dart';
import '../catalog/game_catalog.dart';
import '../profile/local_profile.dart';
import '../theme/universe_tokens.dart';
import '../ui/components/universe_components.dart';

/// The redesigned User Profile destination featuring the Arcade Passport,
/// match stats, unlockable achievement stamps, and permanent gaming identity.
class ProfileScreenRedesigned extends StatelessWidget {
  const ProfileScreenRedesigned({super.key});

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
            Text('GAMING IDENTITY', style: UniverseTokens.labelSmall.copyWith(color: UniverseTokens.accentGold)),
            const SizedBox(height: 2),
            Text('Profile', style: UniverseTokens.displayHero),
            const SizedBox(height: 16),

            // 1. Identity Card
            UniverseCard(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: UniverseTokens.surfaceNested,
                      shape: BoxShape.circle,
                      border: Border.all(color: UniverseTokens.accentPrimary, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text(avatarEmoji, style: const TextStyle(fontSize: 32)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(username, style: UniverseTokens.titleLarge),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            BadgePill(
                              text: 'ONLINE',
                              color: UniverseTokens.onlineSuccess.withAlpha(30),
                              textColor: UniverseTokens.onlineSuccess,
                            ),
                            const SizedBox(width: 8),
                            BadgePill(text: 'LEVEL 4 ARCADE'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Arcade Passport Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('ARCADE PASSPORT', style: UniverseTokens.labelSmall),
                Text('12 STAMPS COLLECTIBLE', style: UniverseTokens.labelSmall.copyWith(color: UniverseTokens.accentGold)),
              ],
            ),
            const SizedBox(height: 12),
            UniverseCard(
              backgroundColor: const Color(0xFF161B26),
              customBorder: Border.all(color: UniverseTokens.accentGold.withAlpha(80), width: 1),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('PASSPORT STATS', style: UniverseTokens.labelSmall.copyWith(color: UniverseTokens.accentGold)),
                      const Text('⭐ 320 XP', style: TextStyle(color: UniverseTokens.accentGold, fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatColumn('18', 'Matches'),
                      _buildStatColumn('12', 'Victories'),
                      _buildStatColumn('67%', 'Win Rate'),
                      _buildStatColumn('5', 'Friends'),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Divider(color: UniverseTokens.border, height: 1),
                  const SizedBox(height: 14),
                  Text('COLLECTED GAME STAMPS', style: UniverseTokens.labelSmall),
                  const SizedBox(height: 12),
                  // Stamps Grid
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final game in GameCatalog.all.take(6))
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: UniverseTokens.surfaceNested,
                            borderRadius: BorderRadius.circular(UniverseTokens.radiusSmall),
                            border: Border.all(color: UniverseTokens.border),
                          ),
                          alignment: Alignment.center,
                          child: Text(game.emoji, style: const TextStyle(fontSize: 20)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 3. Settings & Options
            Text('PREFERENCES', style: UniverseTokens.labelSmall),
            const SizedBox(height: 10),
            UniverseCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _buildOptionRow(Icons.volume_up_rounded, 'Game Audio & Music', true),
                  const Divider(color: UniverseTokens.border, height: 20),
                  _buildOptionRow(Icons.vibration_rounded, 'Haptic Feedback', true),
                  const Divider(color: UniverseTokens.border, height: 20),
                  _buildOptionRow(Icons.privacy_tip_rounded, 'Privacy & Safety', false),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildStatColumn(String val, String label) {
    return Column(
      children: [
        Text(val, style: UniverseTokens.titleLarge.copyWith(fontSize: 20)),
        const SizedBox(height: 2),
        Text(label, style: UniverseTokens.bodyRegular.copyWith(fontSize: 11)),
      ],
    );
  }

  static Widget _buildOptionRow(IconData icon, String title, bool isToggle) {
    return Row(
      children: [
        Icon(icon, size: 20, color: UniverseTokens.textSecondary),
        const SizedBox(width: 14),
        Expanded(
          child: Text(title, style: UniverseTokens.bodyMedium),
        ),
        if (isToggle)
          const Icon(Icons.check_circle_rounded, color: UniverseTokens.accentPrimary, size: 20)
        else
          const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: UniverseTokens.textTertiary),
      ],
    );
  }
}
