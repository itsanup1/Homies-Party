import 'package:flutter/material.dart';
import '../services/sound_service.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_card.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import '../ui/app_transitions.dart';
import 'snl_game_screen.dart';

/// Mode-selection screen for Snakes & Ladders.
/// Lets players choose:
///  • Solo vs Computer (1, 2, or 3 Bots)
///  • Pass & Play (2, 3, or 4 Friends on one device)
class SnlModeSelectScreen extends StatefulWidget {
  const SnlModeSelectScreen({super.key});

  @override
  State<SnlModeSelectScreen> createState() => _SnlModeSelectScreenState();
}

class _SnlModeSelectScreenState extends State<SnlModeSelectScreen> {
  int _botCount = 1; // 1..3 bots (total players = _botCount + 1)
  int _localPlayers = 4; // 2..4 local players

  void _startVsComputer() {
    SoundService.instance.playClick();
    Navigator.of(context).push(
      appPageRoute(
        SnlGameScreen(
          initialPlayerCount: _botCount + 1,
          vsComputer: true,
        ),
      ),
    );
  }

  void _startPassAndPlay() {
    SoundService.instance.playClick();
    Navigator.of(context).push(
      appPageRoute(
        SnlGameScreen(
          initialPlayerCount: _localPlayers,
          vsComputer: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppPalette.backgroundGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const AppBackButton(key: Key('snl_mode_back_button')),
                    const Expanded(
                      child: Text(
                        'Snakes & Ladders',
                        style: AppTextStyles.heading,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 42),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppPalette.panel,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppPalette.ink,
                                  width: 2.5,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: AppPalette.ink,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Text(
                                'CHOOSE YOUR TABLE',
                                style: AppTextStyles.badge.copyWith(
                                  color: AppPalette.confetti,
                                  fontSize: 11,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Solo vs Computer card
                          AppCard(
                            key: const Key('snl_mode_vs_computer_card'),
                            gradientColors: const [
                              Color(0xFF16B67E),
                              Color(0xFF0E7A56),
                            ],
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: AppPalette.cream,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: AppPalette.ink,
                                          width: 2.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.smart_toy_rounded,
                                        color: AppPalette.ink,
                                        size: 28,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Solo vs Computer',
                                            style:
                                                AppTextStyles.heading.copyWith(
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Race against smart CPU bots',
                                            style: AppTextStyles.body.copyWith(
                                              color: Colors.white
                                                  .withValues(alpha: 0.9),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    for (final bots in [1, 2, 3]) ...[
                                      if (bots > 1) const SizedBox(width: 8),
                                      Expanded(
                                        child: _ChoicePill(
                                          key: Key('snl_bot_count_$bots'),
                                          label: bots == 1
                                              ? '1v1 Bot'
                                              : '$bots Bots',
                                          selected: _botCount == bots,
                                          onTap: () {
                                            SoundService.instance.playTap();
                                            setState(() => _botCount = bots);
                                          },
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 14),
                                AppButton(
                                  key: const Key('snl_start_vs_computer'),
                                  text: 'Play vs ${_botCount == 1 ? 'CPU' : '$_botCount Bots'}',
                                  height: 46,
                                  onPressed: _startVsComputer,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Pass & Play (Friends) card
                          AppCard(
                            key: const Key('snl_mode_pass_play_card'),
                            gradientColors: const [
                              Color(0xFF4C2899),
                              Color(0xFF341A6D),
                            ],
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: AppPalette.confetti,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: AppPalette.ink,
                                          width: 2.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.groups_rounded,
                                        color: AppPalette.ink,
                                        size: 28,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Pass & Play',
                                            style:
                                                AppTextStyles.heading.copyWith(
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '2–4 friends on the same device',
                                            style: AppTextStyles.body.copyWith(
                                              color: AppPalette.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    for (final count in [2, 3, 4]) ...[
                                      if (count > 2) const SizedBox(width: 8),
                                      Expanded(
                                        child: _ChoicePill(
                                          key: Key('snl_local_count_$count'),
                                          label: '$count Players',
                                          selected: _localPlayers == count,
                                          onTap: () {
                                            SoundService.instance.playTap();
                                            setState(
                                                () => _localPlayers = count);
                                          },
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 14),
                                AppButton(
                                  key: const Key('snl_start_pass_play'),
                                  text: 'Start $_localPlayers-Player Game',
                                  height: 46,
                                  customGradient: const [
                                    AppPalette.sky,
                                    Color(0xFF1F8CEB),
                                  ],
                                  onPressed: _startPassAndPlay,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppPalette.confetti
              : Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? AppPalette.ink
                : Colors.white.withValues(alpha: 0.22),
            width: selected ? 2.5 : 1.5,
          ),
          boxShadow: selected
              ? const [BoxShadow(color: AppPalette.ink, offset: Offset(0, 2.5))]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? AppPalette.ink : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
