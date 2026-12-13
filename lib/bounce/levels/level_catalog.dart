import '../models/level_data.dart';
import 'level_1.dart';
import 'level_2.dart';
import 'level_3.dart';
import 'level_4.dart';
import 'level_5.dart';
import 'levels_6_to_20.dart';

/// Single source of truth for all 20 Bounce / Roll Quest levels.
class LevelCatalog {
  LevelCatalog._();

  static final List<BounceLevelData Function()> _factories = [
    createLevel1,
    createLevel2,
    createLevel3,
    createLevel4,
    createLevel5,
    createLevel6,
    createLevel7,
    createLevel8,
    createLevel9,
    createLevel10,
    createLevel11,
    createLevel12,
    createLevel13,
    createLevel14,
    createLevel15,
    createLevel16,
    createLevel17,
    createLevel18,
    createLevel19,
    createLevel20,
  ];

  /// Total number of available campaign levels (20).
  static int get totalLevels => _factories.length;

  /// Retrieves a fresh, unplayed instance of the level at [levelNumber] (1-indexed: 1..20).
  static BounceLevelData getLevel(int levelNumber) {
    final clamped = levelNumber.clamp(1, totalLevels);
    return _factories[clamped - 1]();
  }

  /// All 20 level initial blueprints.
  static List<BounceLevelData> getAllLevels() {
    return _factories.map((f) => f()).toList();
  }
}
