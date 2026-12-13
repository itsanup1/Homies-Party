import 'package:flutter/material.dart';

import '../../ui/app_back_button.dart';
import '../../ui/app_card.dart';
import '../../ui/app_palette.dart';
import '../../ui/app_text_styles.dart';
import '../levels/level_catalog.dart';
import '../models/bounce_theme.dart';
import '../models/level_data.dart';
import '../services/bounce_progress_service.dart';
import 'bounce_game_screen.dart';

/// Screen allowing players to browse all 20 campaign levels,
/// inspect their star ratings and best times, and select any unlocked level to play.
class BounceLevelSelectScreen extends StatefulWidget {
  const BounceLevelSelectScreen({super.key});

  @override
  State<BounceLevelSelectScreen> createState() => _BounceLevelSelectScreenState();
}

class _BounceLevelSelectScreenState extends State<BounceLevelSelectScreen> {
  int _unlockedLevel = 1;
  final Map<int, int> _levelStars = {};
  final Map<int, double?> _levelBestTimes = {};
  int _totalStars = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final unlocked = await BounceProgressService.getUnlockedLevel();
    final stars = <int, int>{};
    final times = <int, double?>{};

    for (int i = 1; i <= LevelCatalog.totalLevels; i++) {
      stars[i] = await BounceProgressService.getStarsForLevel(i);
      times[i] = await BounceProgressService.getBestTimeForLevel(i);
    }
    final total = await BounceProgressService.getTotalStarsEarned();

    if (mounted) {
      setState(() {
        _unlockedLevel = unlocked;
        _levelStars.addAll(stars);
        _levelBestTimes.addAll(times);
        _totalStars = total;
        _isLoading = false;
      });
    }
  }

  void _launchLevel(int levelNumber) async {
    if (levelNumber > _unlockedLevel) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BounceGameScreen(initialLevel: levelNumber),
      ),
    );

    // Refresh progress on return from gameplay
    _loadProgress();
  }

  String _formatTime(double? seconds) {
    if (seconds == null) return '--:--';
    final mins = (seconds / 60.0).floor();
    final secs = (seconds % 60.0).floor();
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.backgroundBottom,
      body: SafeArea(
        child: Column(
          children: [
            // Header Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Back to games',
                    child: AppBackButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                  const SizedBox(width: 12.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Roll Quest', style: AppTextStyles.title),
                        Text(
                          'Campaign Level Select',
                          style: AppTextStyles.body.copyWith(color: AppPalette.cream),
                        ),
                      ],
                    ),
                  ),

                  // Total Stars Badge
                  Semantics(
                    label: 'Total stars collected: $_totalStars of ${LevelCatalog.totalLevels * 4}',
                    excludeSemantics: true,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                      decoration: BoxDecoration(
                        color: AppPalette.panel,
                        borderRadius: BorderRadius.circular(20.0),
                        border: Border.all(color: AppPalette.ink, width: 2.0),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, color: AppPalette.confetti, size: 22.0),
                          const SizedBox(width: 4.0),
                          Text(
                            '$_totalStars / ${LevelCatalog.totalLevels * 4}',
                            style: AppTextStyles.bodyBold.copyWith(color: AppPalette.confetti),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Divider(color: AppPalette.ink, height: 1.0, thickness: 1.5),

            // Level List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppPalette.candy))
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                      children: List.generate(LevelCatalog.totalLevels, (index) {
                        final levelNum = index + 1;
                        final level = LevelCatalog.getLevel(levelNum);
                        final isUnlocked = levelNum <= _unlockedLevel;
                        final stars = _levelStars[levelNum] ?? 0;
                        final bestTime = _levelBestTimes[levelNum];

                        return _buildLevelCard(level, isUnlocked, stars, bestTime);
                      }),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLevelCard(
    BounceLevelData level,
    bool isUnlocked,
    int stars,
    double? bestTime,
  ) {
    final theme = BounceLevelTheme.forType(level.themeType);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: Semantics(
        button: isUnlocked,
        label: 'Stage ${level.levelNumber}: ${level.name}, ${theme.name}. ${isUnlocked ? "Unlocked, $stars of 4 relics collected" : "Locked"}',
        excludeSemantics: true,
        child: AppCard(
          onTap: isUnlocked ? () => _launchLevel(level.levelNumber) : null,
          child: Opacity(
          opacity: isUnlocked ? 1.0 : 0.65,
          child: Row(
            children: [
              // Level Number Circle / Lock Icon
              Container(
                width: 54.0,
                height: 54.0,
                decoration: BoxDecoration(
                  color: isUnlocked ? theme.platformTrim : const Color(0xFF475569),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppPalette.ink, width: 2.0),
                ),
                child: Center(
                  child: isUnlocked
                      ? Text(
                          '${level.levelNumber}',
                          style: AppTextStyles.title.copyWith(color: AppPalette.ink),
                        )
                      : const Icon(Icons.lock_rounded, color: Colors.white70, size: 26.0),
                ),
              ),

              const SizedBox(width: 14.0),

              // Level Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            level.name,
                            style: AppTextStyles.heading.copyWith(
                              color: isUnlocked ? Colors.white : Colors.white60,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                          decoration: BoxDecoration(
                            color: theme.platformTrim.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(6.0),
                            border: Border.all(color: theme.platformTrim, width: 1.0),
                          ),
                          child: Text(
                            theme.name.split(' ').first.toUpperCase(),
                            style: AppTextStyles.caption.copyWith(
                              color: theme.platformTrim,
                              fontWeight: FontWeight.bold,
                              fontSize: 10.0,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4.0),
                    Text(
                      level.description,
                      style: AppTextStyles.caption.copyWith(color: Colors.white70),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8.0),

                    // Star badges and Best Time
                    if (isUnlocked)
                      Row(
                        children: [
                          // 4 Star slots
                          Row(
                            children: List.generate(4, (i) {
                              final earned = i < stars;
                              return Icon(
                                Icons.star_rounded,
                                color: earned ? AppPalette.confetti : Colors.white24,
                                size: 18.0,
                              );
                            }),
                          ),
                          const Spacer(),
                          if (bestTime != null)
                            Text(
                              'Best: ${_formatTime(bestTime)}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppPalette.cream,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      )
                    else
                      Text(
                        'Locked • Clear Level ${level.levelNumber - 1} to unlock',
                        style: AppTextStyles.caption.copyWith(
                          color: const Color(0xFFFF758F),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(width: 10.0),

              // Play Arrow indicator
              if (isUnlocked)
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppPalette.cream,
                  size: 20.0,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
}
