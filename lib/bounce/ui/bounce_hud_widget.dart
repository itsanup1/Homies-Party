import 'package:flutter/material.dart';

import '../../ui/app_palette.dart';
import '../../ui/app_text_styles.dart';
import '../physics/bounce_controller.dart';

/// Top Heads-Up Display (HUD) overlay for the Bounce platformer.
/// Displays back button, level title, lives (hearts), stars collected, timer, and pause button.
class BounceHudWidget extends StatelessWidget {
  final BounceController controller;
  final VoidCallback onPause;
  final VoidCallback? onLevelSelect;

  const BounceHudWidget({
    super.key,
    required this.controller,
    required this.onPause,
    this.onLevelSelect,
  });

  String _formatTime(double seconds) {
    final mins = (seconds / 60.0).floor();
    final secs = (seconds % 60.0).floor();
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final totalStars = controller.currentLevel.collectibles.length;
    final collectedStars = controller.collectedStarsCount;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Row 1: Back Button, Hearts, Pause Button
            Row(
              children: [
                // Back navigation button
                Semantics(
                  button: true,
                  label: 'Back to games',
                  child: GestureDetector(
                    key: const Key('bounce_hud_back_button'),
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Container(
                      width: 36.0,
                      height: 36.0,
                      decoration: BoxDecoration(
                        color: AppPalette.panel,
                        borderRadius: BorderRadius.circular(18.0),
                        border: Border.all(color: AppPalette.ink, width: 2.0),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppPalette.cream,
                        size: 20.0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10.0),

                // Hearts (lives)
                Semantics(
                  label: '${controller.hearts} of ${BounceController.maxHearts} hearts remaining',
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                    decoration: BoxDecoration(
                      color: AppPalette.backgroundElevated.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(16.0),
                      border: Border.all(color: AppPalette.ink, width: 2.0),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(BounceController.maxHearts, (index) {
                        final hasHeart = index < controller.hearts;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.0),
                          child: Icon(
                            hasHeart ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            color: hasHeart ? const Color(0xFFEF4444) : Colors.white38,
                            size: 18.0,
                          ),
                        );
                      }),
                    ),
                  ),
                ),

                const Spacer(),

                // Pause button
                Semantics(
                  button: true,
                  label: 'Pause game',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    key: const Key('bounce_hud_pause_button'),
                    onTap: onPause,
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Container(
                        width: 36.0,
                        height: 36.0,
                        decoration: BoxDecoration(
                          color: AppPalette.panel,
                          borderRadius: BorderRadius.circular(18.0),
                          border: Border.all(color: AppPalette.ink, width: 2.0),
                        ),
                        child: const Icon(
                          Icons.pause_rounded,
                          color: AppPalette.cream,
                          size: 20.0,
                        ),
                      ),
                    ),
                  ),
                ),

                if (onLevelSelect != null) ...[
                  const SizedBox(width: 4.0),
                  // Level Select menu shortcut
                  Semantics(
                    button: true,
                    label: 'Select level',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      key: const Key('bounce_hud_level_select_button'),
                      onTap: onLevelSelect,
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Container(
                          width: 36.0,
                          height: 36.0,
                          decoration: BoxDecoration(
                            color: AppPalette.panel,
                            borderRadius: BorderRadius.circular(18.0),
                            border: Border.all(color: AppPalette.ink, width: 2.0),
                          ),
                          child: const Icon(
                            Icons.grid_view_rounded,
                            color: AppPalette.cream,
                            size: 18.0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6.0),

            // Row 2: Level badge, Stars counter, Timer
            Row(
              children: [
                // Level badge & name
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                    decoration: BoxDecoration(
                      color: AppPalette.backgroundElevated.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(14.0),
                      border: Border.all(color: AppPalette.ink, width: 2.0),
                    ),
                    child: Text(
                      'Lv ${controller.currentLevel.levelNumber} • ${controller.currentLevel.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyBold.copyWith(
                        color: AppPalette.cream,
                        fontSize: 12.0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8.0),

                // Stars counter
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: AppPalette.backgroundElevated.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(14.0),
                    border: Border.all(color: AppPalette.ink, width: 2.0),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, color: AppPalette.confetti, size: 16.0),
                      const SizedBox(width: 4.0),
                      Text(
                        '$collectedStars/$totalStars',
                        style: AppTextStyles.bodyBold.copyWith(
                          color: AppPalette.cream,
                          fontSize: 12.0,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6.0),

                // Timer
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: AppPalette.backgroundElevated.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(14.0),
                    border: Border.all(color: AppPalette.ink, width: 2.0),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_outlined, color: AppPalette.mint, size: 14.0),
                      const SizedBox(width: 4.0),
                      Text(
                        _formatTime(controller.elapsedTime),
                        style: AppTextStyles.bodyBold.copyWith(
                          color: AppPalette.cream,
                          fontSize: 12.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
