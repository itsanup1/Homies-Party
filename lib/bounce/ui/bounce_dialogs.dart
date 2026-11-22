import 'package:flutter/material.dart';

import '../../ui/app_button.dart';
import '../../ui/app_card.dart';
import '../../ui/app_palette.dart';
import '../../ui/app_text_styles.dart';
import '../../widgets/winner_banner.dart';

/// Modal dialog shown when the player pauses the game.
class BouncePauseDialog extends StatelessWidget {
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onExit;
  final VoidCallback? onLevelSelect;

  const BouncePauseDialog({
    super.key,
    required this.onResume,
    required this.onRestart,
    required this.onExit,
    this.onLevelSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340.0),
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Game Paused',
                style: AppTextStyles.title,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12.0),
              Text(
                'Catch your breath or select a different level.',
                style: AppTextStyles.body.copyWith(color: AppPalette.cream),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24.0),
              AppButton(
                key: const Key('bounce_pause_resume_btn'),
                text: 'Resume',
                width: double.infinity,
                icon: const Icon(Icons.play_arrow_rounded, color: AppPalette.ink),
                onPressed: onResume,
              ),
              const SizedBox(height: 10.0),
              AppButton(
                key: const Key('bounce_pause_restart_btn'),
                text: 'Restart Level',
                variant: AppButtonVariant.secondary,
                width: double.infinity,
                icon: const Icon(Icons.refresh_rounded, color: AppPalette.cream),
                onPressed: onRestart,
              ),
              if (onLevelSelect != null) ...[
                const SizedBox(height: 10.0),
                AppButton(
                  key: const Key('bounce_pause_level_select_btn'),
                  text: 'Level Select',
                  variant: AppButtonVariant.secondary,
                  width: double.infinity,
                  icon: const Icon(Icons.grid_view_rounded, color: AppPalette.cream),
                  onPressed: onLevelSelect,
                ),
              ],
              const SizedBox(height: 10.0),
              AppButton(
                key: const Key('bounce_pause_exit_btn'),
                text: 'Quit',
                variant: AppButtonVariant.danger,
                width: double.infinity,
                onPressed: onExit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal dialog shown when the player runs out of lives.
class BounceGameOverDialog extends StatelessWidget {
  final String levelName;
  final VoidCallback onTryAgain;
  final VoidCallback? onLevelSelect;

  const BounceGameOverDialog({
    super.key,
    required this.levelName,
    required this.onTryAgain,
    this.onLevelSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340.0),
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.heart_broken_rounded,
                color: Color(0xFFEF4444),
                size: 56.0,
              ),
              const SizedBox(height: 8.0),
              const Text(
                'Out of Lives!',
                style: AppTextStyles.title,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8.0),
              Text(
                'You popped all your hearts in $levelName. Don\'t give up!',
                style: AppTextStyles.body.copyWith(color: AppPalette.cream),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24.0),
              AppButton(
                key: const Key('bounce_game_over_retry_btn'),
                text: 'Try Again',
                width: double.infinity,
                icon: const Icon(Icons.replay_rounded, color: AppPalette.ink),
                onPressed: onTryAgain,
              ),
              if (onLevelSelect != null) ...[
                const SizedBox(height: 10.0),
                AppButton(
                  key: const Key('bounce_game_over_level_select_btn'),
                  text: 'Level Select',
                  variant: AppButtonVariant.secondary,
                  width: double.infinity,
                  icon: const Icon(Icons.grid_view_rounded, color: AppPalette.cream),
                  onPressed: onLevelSelect,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal dialog celebrating level completion with star rankings and replay / next buttons.
class BounceLevelCompleteDialog extends StatelessWidget {
  final int levelNumber;
  final String levelName;
  final int starsCollected;
  final int totalStars;
  final double elapsedTime;
  final VoidCallback onNextLevel;
  final VoidCallback onReplay;
  final VoidCallback? onLevelSelect;

  const BounceLevelCompleteDialog({
    super.key,
    required this.levelNumber,
    required this.levelName,
    required this.starsCollected,
    required this.totalStars,
    required this.elapsedTime,
    required this.onNextLevel,
    required this.onReplay,
    this.onLevelSelect,
  });

  String _formatTime(double seconds) {
    final mins = (seconds / 60.0).floor();
    final secs = (seconds % 60.0).floor();
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340.0),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12.0),
                  Text(
                    'Level $levelNumber Cleared!',
                    style: AppTextStyles.title,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4.0),
                  Text(
                    levelName,
                    style: AppTextStyles.heading.copyWith(color: AppPalette.mint),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18.0),

                  // Star rewards
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(totalStars, (index) {
                      final hasStar = index < starsCollected;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5.0),
                        child: Icon(
                          Icons.star_rounded,
                          color: hasStar ? AppPalette.confetti : Colors.white24,
                          size: 34.0,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12.0),

                  // Stats row
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    decoration: BoxDecoration(
                      color: AppPalette.backgroundBottom.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12.0),
                      border: Border.all(color: AppPalette.ink, width: 1.5),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Time: ${_formatTime(elapsedTime)}', style: AppTextStyles.bodyBold),
                        Text('Stars: $starsCollected/$totalStars', style: AppTextStyles.bodyBold),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20.0),
                  AppButton(
                    key: const Key('bounce_complete_next_btn'),
                    text: 'Next Level',
                    width: double.infinity,
                    icon: const Icon(Icons.arrow_forward_rounded, color: AppPalette.ink),
                    onPressed: onNextLevel,
                  ),
                  const SizedBox(height: 8.0),
                  AppButton(
                    key: const Key('bounce_complete_replay_btn'),
                    text: 'Replay Level',
                    variant: AppButtonVariant.secondary,
                    width: double.infinity,
                    onPressed: onReplay,
                  ),
                  if (onLevelSelect != null) ...[
                    const SizedBox(height: 8.0),
                    AppButton(
                      key: const Key('bounce_complete_level_select_btn'),
                      text: 'Level Select',
                      variant: AppButtonVariant.secondary,
                      width: double.infinity,
                      icon: const Icon(Icons.grid_view_rounded, color: AppPalette.cream),
                      onPressed: onLevelSelect,
                    ),
                  ],
                ],
              ),
            ),

            // Animated Winner banner overlay
            Positioned(
              top: -30.0,
              child: WinnerBanner(
                winnerName: 'STAGE CLEAR',
                winnerColor: AppPalette.confetti,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grand Finale Campaign Victory Modal displayed after conquering Level 5 (Citadel of Brambles).
class BounceCampaignVictoryDialog extends StatelessWidget {
  final int totalStars;
  final double totalTime;
  final VoidCallback onLevelSelect;
  final VoidCallback onReplay;

  const BounceCampaignVictoryDialog({
    super.key,
    required this.totalStars,
    required this.totalTime,
    required this.onLevelSelect,
    required this.onReplay,
  });

  String _formatTime(double seconds) {
    final mins = (seconds / 60.0).floor();
    final secs = (seconds % 60.0).floor();
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 350.0),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 16.0),
                  const Icon(
                    Icons.emoji_events_rounded,
                    color: AppPalette.confetti,
                    size: 64.0,
                  ),
                  const SizedBox(height: 8.0),
                  const Text(
                    'CAMPAIGN CONQUERED!',
                    style: AppTextStyles.title,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6.0),
                  Text(
                    'You cleared all 5 stages of Roll Quest!',
                    style: AppTextStyles.body.copyWith(color: AppPalette.cream),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16.0),

                  // Campaign stats container
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                    decoration: BoxDecoration(
                      color: AppPalette.backgroundBottom.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12.0),
                      border: Border.all(color: AppPalette.ink, width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Stages:', style: AppTextStyles.bodyBold.copyWith(fontSize: 13.0)),
                            Text('5 / 5', style: AppTextStyles.bodyBold.copyWith(color: AppPalette.mint, fontSize: 13.0)),
                          ],
                        ),
                        const SizedBox(height: 6.0),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Stars:', style: AppTextStyles.bodyBold.copyWith(fontSize: 13.0)),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.star_rounded, color: AppPalette.confetti, size: 18.0),
                                const SizedBox(width: 3.0),
                                Text('$totalStars / 20', style: AppTextStyles.bodyBold.copyWith(color: AppPalette.confetti, fontSize: 13.0)),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6.0),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Time:', style: AppTextStyles.bodyBold.copyWith(fontSize: 13.0)),
                            Text(_formatTime(totalTime), style: AppTextStyles.bodyBold.copyWith(fontSize: 13.0)),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24.0),
                  AppButton(
                    key: const Key('bounce_victory_level_select_btn'),
                    text: 'Level Select',
                    width: double.infinity,
                    icon: const Icon(Icons.grid_view_rounded, color: AppPalette.ink),
                    onPressed: onLevelSelect,
                  ),
                  const SizedBox(height: 10.0),
                  AppButton(
                    key: const Key('bounce_victory_replay_btn'),
                    text: 'Play Again',
                    variant: AppButtonVariant.secondary,
                    width: double.infinity,
                    icon: const Icon(Icons.replay_rounded, color: AppPalette.cream),
                    onPressed: onReplay,
                  ),
                ],
              ),
            ),

            // Winner Banner
            Positioned(
              top: -30.0,
              child: WinnerBanner(
                winnerName: 'VICTORY',
                winnerColor: AppPalette.confetti,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
