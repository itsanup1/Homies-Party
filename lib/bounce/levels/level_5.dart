import '../bounce_vec2.dart';
import '../models/bounce_models.dart';
import '../models/bounce_theme.dart';
import '../models/level_data.dart';

/// Level 5: Citadel of Brambles
/// The ultimate platforming test combining wide spike valleys, moving patrols, and tight timing.
BounceLevelData createLevel5() {
  return BounceLevelData(
    levelNumber: 5,
    name: 'Citadel of Brambles',
    description: 'The final gauntlet: time every bounce across dark spikes and lethal obstacles.',
    themeType: BounceThemeType.fortress,
    width: 3200.0,
    height: 850.0,
    spawnPoint: const BounceVec2(80.0, 680.0),
    exitPortal: const BounceExitPortal(
      position: BounceVec2(3120.0, 480.0),
      radius: 26.0,
    ),
    platforms: [
      // Boundaries
      RectPlatform.fromLTRB(-20.0, 0.0, 0.0, 850.0),
      RectPlatform.fromLTRB(3200.0, 0.0, 3220.0, 850.0),

      // Floor 1 (Spawn)
      RectPlatform.fromLTRB(0.0, 730.0, 300.0, 850.0),

      // Ascending pillars over first bramble field
      RectPlatform.fromLTRB(380.0, 660.0, 480.0, 850.0),
      RectPlatform.fromLTRB(560.0, 590.0, 660.0, 850.0),
      RectPlatform.fromLTRB(740.0, 520.0, 840.0, 850.0),

      // Mid castle battlement 1 with checkpoint 1
      RectPlatform.fromLTRB(920.0, 460.0, 1300.0, 850.0),

      // Lower bridge with moving patrol
      RectPlatform.fromLTRB(1400.0, 560.0, 1850.0, 600.0),

      // Mid castle tower with checkpoint 2
      RectPlatform.fromLTRB(1950.0, 480.0, 2300.0, 850.0),

      // Floating stepping ledges over deep abyss
      RectPlatform.fromLTRB(2400.0, 420.0, 2520.0, 460.0),
      RectPlatform.fromLTRB(2620.0, 480.0, 2740.0, 520.0),
      RectPlatform.fromLTRB(2840.0, 420.0, 2960.0, 460.0),

      // Final Citadel Keep exit plateau
      RectPlatform.fromLTRB(3040.0, 540.0, 3200.0, 850.0),
    ],
    hazards: [
      // Spike valley 1
      BounceHazard.spikes(
        id: 'spikes_5_1',
        left: 300.0,
        top: 790.0,
        width: 620.0,
        height: 40.0,
      ),

      // Spike valley 2
      BounceHazard.spikes(
        id: 'spikes_5_2',
        left: 1300.0,
        top: 790.0,
        width: 650.0,
        height: 40.0,
      ),

      // Moving hazard 1 on castle battlement 1
      BounceHazard.moving(
        id: 'patrol_5_1',
        start: const BounceVec2(1020.0, 435.0),
        end: const BounceVec2(1260.0, 435.0),
        width: 28.0,
        height: 28.0,
        speed: 110.0,
      ),

      // Moving hazard 2 on lower bridge
      BounceHazard.moving(
        id: 'patrol_5_2',
        start: const BounceVec2(1460.0, 535.0),
        end: const BounceVec2(1790.0, 535.0),
        width: 28.0,
        height: 28.0,
        speed: 130.0,
      ),

      // Moving hazard 3 on tower 2
      BounceHazard.moving(
        id: 'patrol_5_3',
        start: const BounceVec2(2020.0, 455.0),
        end: const BounceVec2(2240.0, 455.0),
        width: 28.0,
        height: 28.0,
        speed: 115.0,
      ),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_5_1',
        position: const BounceVec2(960.0, 410.0),
        triggerZone: RectPlatform.fromLTRB(930.0, 340.0, 990.0, 460.0),
      ),
      BounceCheckpoint(
        id: 'cp_5_2',
        position: const BounceVec2(2200.0, 430.0),
        triggerZone: RectPlatform.fromLTRB(2170.0, 360.0, 2230.0, 480.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_5_1', position: BounceVec2(610.0, 510.0)),
      BounceCollectible(id: 'c_5_2', position: BounceVec2(1625.0, 480.0)),
      BounceCollectible(id: 'c_5_3', position: BounceVec2(2680.0, 410.0)),
      BounceCollectible(id: 'c_5_bonus', position: BounceVec2(2680.0, 310.0)),
      BounceCollectible(id: 'coin_5_1', position: BounceVec2(950.0, 430.0), type: CollectibleType.coin),
      BounceCollectible(id: 'coin_5_2', position: BounceVec2(1890.0, 410.0), type: CollectibleType.coin),
    ],
    hasWaterfalls: true,
    movingPlatforms: const [
      MovingPlatform(id: 'mp_5_1', start: BounceVec2(880.0, 490.0), end: BounceVec2(1040.0, 490.0), width: 92.0, speed: 64.0),
    ],
    crushers: const [
      CrusherTrap(id: 'cr_5_1', x: 1420.0, topY: 180.0, bottomY: 440.0, cycleSeconds: 2.3),
    ],
    seesaws: const [
      SeesawPlatform(id: 'sw_5_1', pivot: BounceVec2(1900.0, 470.0), halfLength: 74.0),
    ],
    spinners: const [
      RotatingSpinner(id: 'spin_5_1', center: BounceVec2(2410.0, 400.0), armLength: 54.0, angularSpeed: -1.8),
    ],
    enemies: const [
      BounceEnemy(
        id: 'en_5_bee',
        kind: BounceEnemyKind.bee,
        start: BounceVec2(1150.0, 400.0),
        end: BounceVec2(1310.0, 400.0),
        size: 30.0,
        speed: 74.0,
      ),
    ],
  );
}

