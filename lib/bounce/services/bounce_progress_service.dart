import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight persistence service for Bounce Tales campaign progress.
/// Manages unlocked levels, star achievements, best completion times,
/// and total campaign stars using namespaced SharedPreferences keys.
class BounceProgressService {
  static const String keyPrefix = 'homies_party_bounce_';
  static const String keyUnlockedLevel = '${keyPrefix}unlocked_level';
  static const int totalLevels = 20;

  /// Retrieves the highest unlocked level number (1 through 20, default 1).
  static Future<int> getUnlockedLevel() async {
    final prefs = await SharedPreferences.getInstance();
    final unlocked = prefs.getInt(keyUnlockedLevel) ?? 1;
    return unlocked.clamp(1, totalLevels);
  }

  /// Retrieves the highest star record for [levelNumber] (0 through 4).
  static Future<int> getStarsForLevel(int levelNumber) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('${keyPrefix}level_${levelNumber}_stars') ?? 0;
  }

  /// Retrieves the fastest completion time in seconds for [levelNumber], or null if unplayed.
  static Future<double?> getBestTimeForLevel(int levelNumber) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble('${keyPrefix}level_${levelNumber}_best_time');
  }

  /// Computes the total stars earned across all campaign stages.
  static Future<int> getTotalStarsEarned() async {
    int total = 0;
    for (int i = 1; i <= totalLevels; i++) {
      total += await getStarsForLevel(i);
    }
    return total;
  }

  /// Computes the total best completion time across all campaign stages (sum of recorded best times).
  static Future<double> getTotalBestTime() async {
    double total = 0.0;
    for (int i = 1; i <= totalLevels; i++) {
      final t = await getBestTimeForLevel(i);
      if (t != null) {
        total += t;
      }
    }
    return total;
  }

  /// Records completion of [levelNumber] with [starsEarned] and [elapsedTimeSeconds].
  /// Unlocks the next level, updates best star rating, and saves the fastest time.
  static Future<void> recordLevelCompletion({
    required int levelNumber,
    required int starsEarned,
    required double elapsedTimeSeconds,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Update stars if higher than recorded
    final currentStars = prefs.getInt('${keyPrefix}level_${levelNumber}_stars') ?? 0;
    if (starsEarned > currentStars) {
      await prefs.setInt('${keyPrefix}level_${levelNumber}_stars', starsEarned);
    }

    // 2. Update best time if faster or first recorded time
    final currentBest = prefs.getDouble('${keyPrefix}level_${levelNumber}_best_time');
    if (currentBest == null || elapsedTimeSeconds < currentBest) {
      await prefs.setDouble(
        '${keyPrefix}level_${levelNumber}_best_time',
        elapsedTimeSeconds,
      );
    }

    // 3. Unlock subsequent level
    if (levelNumber < totalLevels) {
      final currentUnlocked = prefs.getInt(keyUnlockedLevel) ?? 1;
      final nextLevel = levelNumber + 1;
      if (nextLevel > currentUnlocked) {
        await prefs.setInt(keyUnlockedLevel, math.min(nextLevel, totalLevels));
      }
    }
  }

  /// Resets all Bounce campaign progress back to Level 1.
  static Future<void> resetProgress() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyUnlockedLevel);
    for (int i = 1; i <= totalLevels; i++) {
      await prefs.remove('${keyPrefix}level_${i}_stars');
      await prefs.remove('${keyPrefix}level_${i}_best_time');
    }
  }
}

