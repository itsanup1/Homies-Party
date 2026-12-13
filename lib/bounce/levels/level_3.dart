import '../bounce_vec2.dart';
import '../models/bounce_models.dart';
import '../models/bounce_theme.dart';
import '../models/level_data.dart';

/// Level 3: Spike Cavern
/// Introduces static floor spikes, narrow corridors, and precision jumping.
BounceLevelData createLevel3() {
  return BounceLevelData(
    levelNumber: 3,
    name: 'Spike Cavern',
    description: 'Avoid razor-sharp ground spikes and time your leaps with care.',
    themeType: BounceThemeType.cavern,
    width: 2400.0,
    height: 750.0,
    spawnPoint: const BounceVec2(80.0, 580.0),
    exitPortal: const BounceExitPortal(
      position: BounceVec2(2300.0, 490.0),
      radius: 26.0,
    ),
    platforms: [
      // Boundaries
      RectPlatform.fromLTRB(-20.0, 0.0, 0.0, 750.0),
      RectPlatform.fromLTRB(2400.0, 0.0, 2420.0, 750.0),

      // Floor 1
      RectPlatform.fromLTRB(0.0, 630.0, 350.0, 750.0),

      // Low ceiling overhang
      RectPlatform.fromLTRB(260.0, 440.0, 460.0, 480.0),

      // Platform over first spike pit
      RectPlatform.fromLTRB(440.0, 560.0, 600.0, 600.0),
      RectPlatform.fromLTRB(680.0, 510.0, 840.0, 550.0),

      // Mid floor with checkpoint
      RectPlatform.fromLTRB(930.0, 580.0, 1260.0, 750.0),

      // Spike valley stone pillars
      RectPlatform.fromLTRB(1360.0, 520.0, 1480.0, 750.0),
      RectPlatform.fromLTRB(1580.0, 460.0, 1700.0, 750.0),
      RectPlatform.fromLTRB(1800.0, 520.0, 1920.0, 750.0),

      // Raised ledge to exit
      RectPlatform.fromLTRB(2030.0, 550.0, 2400.0, 750.0),
    ],
    hazards: [
      // Spike bed 1: below first jumping sequence
      BounceHazard.spikes(
        id: 'spikes_3_1',
        left: 350.0,
        top: 670.0,
        width: 580.0,
        height: 40.0,
      ),

      // Spike bed 2: between pillars
      BounceHazard.spikes(
        id: 'spikes_3_2',
        left: 1260.0,
        top: 690.0,
        width: 100.0,
        height: 30.0,
      ),
      BounceHazard.spikes(
        id: 'spikes_3_3',
        left: 1480.0,
        top: 690.0,
        width: 100.0,
        height: 30.0,
      ),
      BounceHazard.spikes(
        id: 'spikes_3_4',
        left: 1700.0,
        top: 690.0,
        width: 100.0,
        height: 30.0,
      ),
      BounceHazard.spikes(
        id: 'spikes_3_5',
        left: 1920.0,
        top: 690.0,
        width: 110.0,
        height: 30.0,
      ),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_3_1',
        position: const BounceVec2(1000.0, 530.0),
        triggerZone: RectPlatform.fromLTRB(970.0, 460.0, 1030.0, 580.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_3_1', position: BounceVec2(520.0, 500.0)),
      BounceCollectible(id: 'c_3_2', position: BounceVec2(1080.0, 510.0)),
      BounceCollectible(id: 'c_3_3', position: BounceVec2(1640.0, 400.0)),
      BounceCollectible(id: 'c_3_bonus', position: BounceVec2(360.0, 370.0)),
      BounceCollectible(id: 'coin_3_1', position: BounceVec2(760.0, 480.0), type: CollectibleType.coin),
      BounceCollectible(id: 'coin_3_2', position: BounceVec2(1320.0, 460.0), type: CollectibleType.coin),
    ],
    crushers: const [
      CrusherTrap(id: 'cr_3_1', x: 640.0, topY: 220.0, bottomY: 465.0, cycleSeconds: 2.8),
      CrusherTrap(id: 'cr_3_2', x: 1380.0, topY: 190.0, bottomY: 435.0, cycleSeconds: 2.4, phaseOffset: 1.1),
    ],
    collapsingPlatforms: const [
      CollapsingPlatform(id: 'col_3_1', left: 840.0, top: 530.0, width: 92.0),
    ],
  );
}

