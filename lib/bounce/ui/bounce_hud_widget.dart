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

                // Hearts (lives) in stone-framed bevelled plaque matching References 1 & 2
                Semantics(
                  label: '${controller.hearts} of ${BounceController.maxHearts} hearts remaining',
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
                    decoration: const BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage('assets/bounce/art/hud_hearts_frame.png'),
                        fit: BoxFit.fill,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ...List.generate(BounceController.maxHearts, (index) {
                          final hasHeart = index < controller.hearts;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1.5),
                            child: Image.asset(
                              hasHeart
                                  ? 'assets/bounce/art/heart.png'
                                  : 'assets/bounce/art/heart_empty.png',
                              width: 17.0,
                              height: 17.0,
                              errorBuilder: (_, _, _) => Icon(
                                hasHeart ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                color: hasHeart ? const Color(0xFFE5252A) : const Color(0xFF5D4D3E),
                                size: 16.0,
                              ),
                            ),
                          );
                        }),
                        const SizedBox(width: 4.0),
                        Text(
                          'x ${controller.hearts}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.0,
                            fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: Colors.black87, offset: Offset(0, 1))],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 6.0),

                // Center Stone-framed Star Progress Bar (matching References 1 & 2)
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 230.0),
                      child: Container(
                        height: 30.0,
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
                        decoration: const BoxDecoration(
                          image: DecorationImage(
                            image: AssetImage('assets/bounce/art/hud_star_bar_frame.png'),
                            fit: BoxFit.fill,
                          ),
                        ),
                        child: Row(
                          children: [
                            Image.asset(
                              'assets/bounce/art/star.png',
                              width: 18.0,
                              height: 18.0,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.star_rounded,
                                color: Color(0xFFFFD52E),
                                size: 18.0,
                              ),
                            ),
                            const SizedBox(width: 5.0),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4.0),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(color: const Color(0xFF6B5C4A)),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: totalStars > 0
                                            ? (collectedStars / totalStars).clamp(0.0, 1.0)
                                            : 0.0,
                                        child: Container(
                                          decoration: const BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [Color(0xFFFFE566), Color(0xFFF5A623)],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$collectedStars/$totalStars',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.0,
                                        fontWeight: FontWeight.w900,
                                        shadows: [Shadow(color: Colors.black87, offset: Offset(0, 1))],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 6.0),

                // Glossy gold pause button (matching References 1 & 2)
                Semantics(
                  button: true,
                  label: 'Pause game',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    key: const Key('bounce_hud_pause_button'),
                    onTap: onPause,
                    child: Padding(
                      padding: const EdgeInsets.all(2.0),
                      child: Image.asset(
                        'assets/bounce/art/btn_pause.png',
                        width: 40.0,
                        height: 40.0,
                        errorBuilder: (_, _, _) => Container(
                          width: 38.0,
                          height: 38.0,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFFFFE066), Color(0xFFF5A623)],
                            ),
                            borderRadius: BorderRadius.circular(10.0),
                            border: Border.all(color: const Color(0xFF6B4200), width: 2.2),
                          ),
                          child: const Icon(Icons.pause_rounded, color: Colors.white, size: 22.0),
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
                    padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 3.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFF9E8D76).withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(6.0),
                      border: Border.all(color: const Color(0xFFD6C7B0), width: 1.8),
                    ),
                    child: Text(
                      'Lv ${controller.currentLevel.levelNumber} • ${controller.currentLevel.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyBold.copyWith(
                        color: Colors.white,
                        fontSize: 11.5,
                      ),
                    ),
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
