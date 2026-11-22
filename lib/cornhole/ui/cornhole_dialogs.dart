import 'package:flutter/material.dart';
import '../../ui/app_button.dart';
import '../../ui/app_dialog.dart';
import '../../ui/app_palette.dart';
import '../../ui/app_text_styles.dart';
import '../models/cornhole_models.dart';

/// Dialogs for Cornhole: Rules, Pause, and Match Over.
class CornholeDialogs {
  CornholeDialogs._();

  /// Shows the Cornhole rules dialog.
  static Future<void> showRules(BuildContext context) {
    return AppDialog.show(
      context: context,
      title: 'How to Play Cornhole',
      icon: const Icon(Icons.help_outline_rounded, color: AppPalette.confetti, size: 24),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildRuleRow(
              '🎯',
              'Aim & Toss',
              'Drag back on screen to aim and pull power, then release to launch the beanbag toward the board.',
            ),
            const SizedBox(height: 12),
            _buildRuleRow(
              '🕳️',
              'In the Hole = 3 Pts',
              'Any bag that falls through the regulation hole scores 3 points.',
            ),
            const SizedBox(height: 12),
            _buildRuleRow(
              '🪵',
              'On the Board = 1 Pt',
              'Any bag resting on the board surface at the end of the round scores 1 point.',
            ),
            const SizedBox(height: 12),
            _buildRuleRow(
              '🌱',
              'Ground / Off = 0 Pts',
              'Bags that land on grass or slide off the board score nothing.',
            ),
            const SizedBox(height: 12),
            _buildRuleRow(
              '⚖️',
              'Cancellation Scoring',
              '4 bags each per round. At round end, player points cancel out! Winner receives the net difference.',
            ),
            const SizedBox(height: 12),
            _buildRuleRow(
              '🏆',
              'Winning the Match',
              'First to reach 21 points wins! If after 8 rounds neither reaches 21, the highest score wins.',
            ),
            const SizedBox(height: 12),
            _buildRuleRow(
              '💥',
              'Tactical Bumps',
              'You can knock opponent bags off the board, or push your own bags into the hole!',
            ),
          ],
        ),
      ),
      actions: [
        AppButton(
          key: const Key('cornhole_rules_close_button'),
          text: 'Got It!',
          width: 140,
          height: 48,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }

  static Widget _buildRuleRow(String emoji, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 22)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextStyles.bodyBold.copyWith(
                  color: AppPalette.cream,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: AppTextStyles.caption.copyWith(
                  color: AppPalette.cream.withValues(alpha: 0.8),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Shows the pause menu dialog.
  static Future<String?> showPause(BuildContext context) {
    return showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppPalette.backgroundElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppPalette.glassBorder, width: 1.5),
        ),
        title: const Center(
          child: Text(
            'Game Paused',
            style: AppTextStyles.heading,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppButton(
              key: const Key('cornhole_pause_resume_button'),
              text: 'Resume Match',
              width: double.infinity,
              height: 48,
              onPressed: () => Navigator.of(ctx).pop('resume'),
            ),
            const SizedBox(height: 12),
            AppButton(
              key: const Key('cornhole_pause_restart_button'),
              text: 'Restart Match',
              width: double.infinity,
              height: 48,
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop('restart'),
            ),
            const SizedBox(height: 12),
            AppButton(
              key: const Key('cornhole_pause_quit_button'),
              text: 'Quit to Menu',
              width: double.infinity,
              height: 48,
              variant: AppButtonVariant.danger,
              onPressed: () => Navigator.of(ctx).pop('quit'),
            ),
          ],
        ),
      ),
    );
  }

  /// Shows match game-over dialog.
  static Future<String?> showGameOver({
    required BuildContext context,
    required CornholeMatchState matchState,
    required VoidCallback onPlayAgain,
    required VoidCallback onQuit,
  }) {
    final winner = matchState.matchWinner;
    final String winnerTitle;
    if (winner != null) {
      if (matchState.mode == CornholeGameMode.vsComputer) {
        winnerTitle = winner == CornholePlayer.red ? 'You Win! 🏆' : 'Computer Wins! 🤖';
      } else {
        winnerTitle = '${winner.displayName} Wins! 🏆';
      }
    } else {
      winnerTitle = 'Match Tied! 🤝';
    }

    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppPalette.backgroundElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppPalette.confetti, width: 2.0),
        ),
        title: Column(
          children: [
            const Text('🎉', style: TextStyle(fontSize: 44)),
            const SizedBox(height: 6),
            Text(
              winnerTitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.title.copyWith(fontSize: 24),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppPalette.panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppPalette.glassBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(
                        'Red',
                        style: AppTextStyles.bodyBold.copyWith(
                          color: CornholePlayer.red.lightColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${matchState.redTotalScore}',
                        style: AppTextStyles.title.copyWith(fontSize: 32),
                      ),
                    ],
                  ),
                  Text(
                    'VS',
                    style: AppTextStyles.subheading.copyWith(
                      color: AppPalette.confetti,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Column(
                    children: [
                      Text(
                        matchState.mode == CornholeGameMode.vsComputer ? 'CPU' : 'Blue',
                        style: AppTextStyles.bodyBold.copyWith(
                          color: CornholePlayer.blue.lightColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${matchState.blueTotalScore}',
                        style: AppTextStyles.title.copyWith(fontSize: 32),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Completed in ${matchState.currentRound} rounds',
              style: AppTextStyles.caption.copyWith(color: AppPalette.cream),
            ),
            const SizedBox(height: 18),
            AppButton(
              key: const Key('cornhole_gameover_playagain_button'),
              text: 'Play Again',
              width: double.infinity,
              height: 48,
              onPressed: () {
                Navigator.of(ctx).pop('play_again');
                onPlayAgain();
              },
            ),
            const SizedBox(height: 10),
            AppButton(
              key: const Key('cornhole_gameover_menu_button'),
              text: 'Main Menu',
              width: double.infinity,
              height: 48,
              variant: AppButtonVariant.secondary,
              onPressed: () {
                Navigator.of(ctx).pop('menu');
                onQuit();
              },
            ),
          ],
        ),
      ),
    );
  }
}
