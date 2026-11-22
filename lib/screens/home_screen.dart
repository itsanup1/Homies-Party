import 'dart:math';
import 'package:flutter/material.dart';

import '../catalog/game_catalog.dart';
import '../catalog/game_tile.dart';
import '../profile/local_profile.dart';
import '../theme/universe_tokens.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import '../ui/app_transitions.dart';
import '../ui/components/game_detail_sheet.dart';
import '../ui/components/universe_components.dart';
import 'online_lobby_screen.dart';

/// Home: the banner art with the wordmark, one big way to play with friends,
/// and every game in [GameCatalog] as a sticker.
/// Enhanced with Gen-Z digital arcade tokens, personalized presence, and the Wildcard encounter card.
class HomeScreen extends StatelessWidget {
  final VoidCallback? onBrowseGames;
  final VoidCallback? onDiscover;

  const HomeScreen({super.key, this.onBrowseGames, this.onDiscover});

  @override
  Widget build(BuildContext context) {
    final profile = LocalProfileStore.current?.profile;
    final username = profile?.nickname ?? 'Player';
    final avatarEmoji = avatarPresetOf(profile?.avatar)?.emoji ?? '👾';

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppPalette.backgroundGradient,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Personalized Greeting & Presence Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HOMIES UNIVERSE',
                            style: UniverseTokens.labelSmall.copyWith(
                              color: UniverseTokens.accentPrimary,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Hey, $username',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.heading.copyWith(
                              color: AppPalette.cream,
                              fontSize: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: UniverseTokens.surfaceNested,
                        shape: BoxShape.circle,
                        border: Border.all(color: UniverseTokens.borderStrong),
                      ),
                      alignment: Alignment.center,
                      child: Text(avatarEmoji, style: const TextStyle(fontSize: 18)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                const _Hero(),
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    'Find a game. Find your people.',
                    style: AppTextStyles.heading.copyWith(
                      color: AppPalette.cream,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                AppButton(
                  key: const Key('home_online_lobby_fab'),
                  text: 'Play with friends',
                  width: double.infinity,
                  height: 58,
                  icon: const Icon(
                    Icons.celebration_rounded,
                    color: AppPalette.ink,
                  ),
                  onPressed: () =>
                      Navigator.of(context)
                          .push(appPageRoute(const OnlineLobbyScreen())),
                ),
                const SizedBox(height: 14),

                // Tactical Wildcard Encounter Card
                _WildcardBanner(),
                const SizedBox(height: 20),

                const Text('Pick a game', style: AppTextStyles.title),
                const SizedBox(height: 14),
                GameGrid(games: GameCatalog.all, keyPrefix: 'home'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Wildcard button widget with Serendipity generator.
class _WildcardBanner extends StatefulWidget {
  @override
  State<_WildcardBanner> createState() => _WildcardBannerState();
}

class _WildcardBannerState extends State<_WildcardBanner> {
  bool _isGenerating = false;

  void _triggerWildcard() async {
    setState(() => _isGenerating = true);
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    setState(() => _isGenerating = false);

    final randomGame = GameCatalog.all[Random().nextInt(GameCatalog.all.length)];
    GameDetailSheet.show(context, randomGame);
  }

  @override
  Widget build(BuildContext context) {
    return UniverseCard(
      backgroundColor: const Color(0xFF141E18),
      customBorder: Border.all(color: UniverseTokens.accentWildcard.withAlpha(120), width: 1.5),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              BadgePill(
                text: 'SIGNATURE ENCOUNTER',
                color: UniverseTokens.accentWildcard.withAlpha(40),
                textColor: UniverseTokens.accentWildcard,
              ),
              const Icon(Icons.flash_on_rounded, color: UniverseTokens.accentWildcard, size: 18),
            ],
          ),
          const SizedBox(height: 8),
          Text('The Wildcard', style: UniverseTokens.titleMedium),
          const SizedBox(height: 2),
          Text(
            'Tap for a random duel or arcade challenge.',
            style: UniverseTokens.bodyRegular.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 12),
          UniverseButton(
            label: _isGenerating ? 'DISCOVERING...' : 'TAP FOR WILDCARD',
            variant: UniverseButtonVariant.wildcard,
            isFullWidth: true,
            height: 44,
            icon: _isGenerating
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                : const Icon(Icons.casino_rounded, color: Colors.black, size: 18),
            onPressed: _isGenerating ? null : _triggerWildcard,
          ),
        ],
      ),
    );
  }
}

/// Banner art with the wordmark sitting on it.
class _Hero extends StatelessWidget {
  const _Hero();

  static const _wordmark = TextStyle(
    fontFamily: 'Knewave',
    fontSize: 46,
    height: 1.0,
  );

  Widget _outlined(String text, Color fill) => Stack(
    children: [
      Text(
        text,
        style: _wordmark.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8
            ..strokeJoin = StrokeJoin.round
            ..color = AppPalette.ink,
        ),
      ),
      Text(text, style: _wordmark.copyWith(color: fill)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: 'Homies: Party. Find a game. Find your people.',
      excludeSemantics: true,
      child: Container(
        height: 154,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppPalette.ink, width: 3),
          boxShadow: const [
            BoxShadow(color: AppPalette.ink, offset: Offset(0, 6)),
          ],
          image: const DecorationImage(
            image: AssetImage('assets/images/small/banner.webp'),
            fit: BoxFit.cover,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _outlined('HOMIES', AppPalette.cream),
              Align(
                alignment: Alignment.bottomRight,
                child: _outlined('PARTY', AppPalette.confetti),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
