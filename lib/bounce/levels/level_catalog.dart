import '../models/level_data.dart';
import 'level_1.dart';
import 'level_2.dart';
import 'level_3.dart';
import 'level_4.dart';
import 'level_5.dart';

/// Single source of truth for all Bounce levels.
class LevelCatalog {
  LevelCatalog._();

  static final List<BounceLevelData Function()> _factories = [
    createLevel1,
    createLevel2,
    createLevel3,
    createLevel4,
    createLevel5,
  ];

  /// Total number of available starter levels.
  static int get totalLevels => _factories.length;

  /// Retrieves a fresh, unplayed instance of the level at [levelNumber] (1-indexed: 1..5).
  static BounceLevelData getLevel(int levelNumber) {
    final clamped = levelNumber.clamp(1, totalLevels);
    return _factories[clamped - 1]();
  }

  /// All 5 level initial blueprints.
  static List<BounceLevelData> getAllLevels() {
    return _factories.map((f) => f()).toList();
  }
}

