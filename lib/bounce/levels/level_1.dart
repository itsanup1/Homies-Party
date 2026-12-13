import '../bounce_vec2.dart';
import '../models/bounce_models.dart';
import '../models/bounce_theme.dart';
import '../models/level_data.dart';

/// Level 1: Meadow Roll
/// Introduces basic rolling, jumping over small gaps, collecting crystal relics, and reaching the gateway.
BounceLevelData createLevel1() {
  return BounceLevelData(
    levelNumber: 1,
    name: 'Meadow Roll',
    description: 'Learn the basics of rolling, jumping, and collecting crystal relics.',
    themeType: BounceThemeType.meadow,
    width: 1600.0,
    height: 600.0,
    spawnPoint: const BounceVec2(80.0, 450.0),
    exitPortal: const BounceExitPortal(
      position: BounceVec2(1520.0, 440.0),
      radius: 26.0,
    ),
    platforms: [
      // Left boundary wall
      RectPlatform.fromLTRB(-20.0, 0.0, 0.0, 600.0),
      // Right boundary wall
      RectPlatform.fromLTRB(1600.0, 0.0, 1620.0, 600.0),

      // Floor 1 (Spawn area)
      RectPlatform.fromLTRB(0.0, 500.0, 400.0, 600.0),

      // Low step
      RectPlatform.fromLTRB(300.0, 450.0, 420.0, 500.0),

      // Floating platform over first gap
      RectPlatform.fromLTRB(490.0, 410.0, 680.0, 450.0),

      // Mid floor with checkpoint
      RectPlatform.fromLTRB(750.0, 500.0, 1100.0, 600.0),

      // Elevated bridge platform
      RectPlatform.fromLTRB(1170.0, 430.0, 1380.0, 470.0),

      // Exit platform
      RectPlatform.fromLTRB(1440.0, 500.0, 1600.0, 600.0),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_1_1',
        position: const BounceVec2(800.0, 450.0),
        triggerZone: RectPlatform.fromLTRB(780.0, 380.0, 840.0, 500.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_1_1', position: BounceVec2(360.0, 390.0)),
      BounceCollectible(id: 'c_1_2', position: BounceVec2(585.0, 355.0)),
      BounceCollectible(id: 'c_1_3', position: BounceVec2(1275.0, 375.0)),
      BounceCollectible(id: 'c_1_bonus', position: BounceVec2(1275.0, 310.0)),
      BounceCollectible(id: 'coin_1_1', position: BounceVec2(550.0, 355.0), type: CollectibleType.coin),
      BounceCollectible(id: 'coin_1_2', position: BounceVec2(620.0, 355.0), type: CollectibleType.coin),
      BounceCollectible(id: 'coin_1_3', position: BounceVec2(880.0, 410.0), type: CollectibleType.coin),
    ],
    hazards: const [],
    enemies: const [
      BounceEnemy(
        id: 'en_1_crate',
        kind: BounceEnemyKind.angryCrate,
        start: BounceVec2(240.0, 456.0),
        end: BounceVec2(390.0, 456.0),
        speed: 45.0,
      ),
    ],
    crates: const [
      PushableCrate(id: 'crate_1_1', position: BounceVec2(960.0, 412.0)),
    ],
  );
}

