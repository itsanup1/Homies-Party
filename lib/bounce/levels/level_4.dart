import '../bounce_vec2.dart';
import '../models/bounce_models.dart';
import '../models/bounce_theme.dart';
import '../models/level_data.dart';

/// Level 4: Hazard Ruins
/// Introduces moving hazard patrols and multi-tier platform layouts.
BounceLevelData createLevel4() {
  return BounceLevelData(
    levelNumber: 4,
    name: 'Hazard Ruins',
    description: 'Dodge patrolling spike beetles and navigate ancient mechanisms.',
    themeType: BounceThemeType.ruins,
    width: 2800.0,
    height: 800.0,
    spawnPoint: const BounceVec2(80.0, 620.0),
    exitPortal: const BounceExitPortal(
      position: BounceVec2(2720.0, 520.0),
      radius: 26.0,
    ),
    platforms: [
      // Boundaries
      RectPlatform.fromLTRB(-20.0, 0.0, 0.0, 800.0),
      RectPlatform.fromLTRB(2800.0, 0.0, 2820.0, 800.0),

      // Floor 1
      RectPlatform.fromLTRB(0.0, 680.0, 320.0, 800.0),

      // Platform with moving patrol 1
      RectPlatform.fromLTRB(400.0, 620.0, 750.0, 660.0),

      // Stepping stones
      RectPlatform.fromLTRB(820.0, 560.0, 940.0, 600.0),

      // Mid floor 1 with checkpoint 1
      RectPlatform.fromLTRB(1020.0, 500.0, 1340.0, 800.0),

      // Elevated upper tier with moving patrol 2
      RectPlatform.fromLTRB(1420.0, 420.0, 1850.0, 460.0),

      // Mid floor 2 with checkpoint 2
      RectPlatform.fromLTRB(1940.0, 520.0, 2220.0, 800.0),

      // Final gauntlet platforms
      RectPlatform.fromLTRB(2300.0, 460.0, 2450.0, 500.0),
      RectPlatform.fromLTRB(2530.0, 520.0, 2640.0, 560.0),

      // Exit platform
      RectPlatform.fromLTRB(2680.0, 580.0, 2800.0, 800.0),
    ],
    hazards: [
      // Ground spike bed beneath the upper tier
      BounceHazard.spikes(
        id: 'spikes_4_1',
        left: 1340.0,
        top: 740.0,
        width: 600.0,
        height: 40.0,
      ),

      // Moving hazard 1 patrolling platform 1
      BounceHazard.moving(
        id: 'patrol_4_1',
        start: const BounceVec2(440.0, 595.0),
        end: const BounceVec2(710.0, 595.0),
        width: 28.0,
        height: 28.0,
        speed: 95.0,
      ),

      // Moving hazard 2 patrolling upper tier
      BounceHazard.moving(
        id: 'patrol_4_2',
        start: const BounceVec2(1480.0, 395.0),
        end: const BounceVec2(1800.0, 395.0),
        width: 28.0,
        height: 28.0,
        speed: 120.0,
      ),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_4_1',
        position: const BounceVec2(1100.0, 450.0),
        triggerZone: RectPlatform.fromLTRB(1070.0, 380.0, 1130.0, 500.0),
      ),
      BounceCheckpoint(
        id: 'cp_4_2',
        position: const BounceVec2(2020.0, 470.0),
        triggerZone: RectPlatform.fromLTRB(1990.0, 400.0, 2050.0, 520.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_4_1', position: BounceVec2(575.0, 540.0)),
      BounceCollectible(id: 'c_4_2', position: BounceVec2(1635.0, 340.0)),
      BounceCollectible(id: 'c_4_3', position: BounceVec2(2375.0, 390.0)),
      BounceCollectible(id: 'c_4_bonus', position: BounceVec2(1650.0, 270.0)),
      BounceCollectible(id: 'coin_4_1', position: BounceVec2(920.0, 430.0), type: CollectibleType.coin),
      BounceCollectible(id: 'coin_4_2', position: BounceVec2(1820.0, 420.0), type: CollectibleType.coin),
    ],
    spinners: const [
      RotatingSpinner(id: 'spin_4_1', center: BounceVec2(1290.0, 430.0), armLength: 56.0, angularSpeed: 1.5),
    ],
    fallingBlocks: const [
      FallingBlock(id: 'fb_4_1', left: 1760.0, startTop: 260.0, maxFallDistance: 170.0),
    ],
    crates: const [
      PushableCrate(id: 'crate_4_1', position: BounceVec2(840.0, 440.0)),
    ],
    enemies: const [
      BounceEnemy(
        id: 'en_4_tiki',
        kind: BounceEnemyKind.tiki,
        start: BounceVec2(2100.0, 465.0),
        end: BounceVec2(2260.0, 465.0),
        speed: 68.0,
      ),
    ],
  );
}

