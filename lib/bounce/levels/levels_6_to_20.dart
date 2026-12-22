import '../bounce_vec2.dart';
import '../models/bounce_models.dart';
import '../models/bounce_theme.dart';
import '../models/level_data.dart';

/// Levels 6–20 for Roll Quest, expanding the campaign to 20 progressive stages
/// under one unified 2D cartoon platformer visual identity.

BounceLevelData createLevel6() {
  return BounceLevelData(
    levelNumber: 6,
    name: 'Crusher Crossing',
    description: 'Time your rolls beneath slamming jungle crushers.',
    themeType: BounceThemeType.meadow,
    width: 1900.0,
    height: 700.0,
    spawnPoint: const BounceVec2(90.0, 480.0),
    exitPortal: const BounceExitPortal(position: BounceVec2(1790.0, 460.0)),
    platforms: [
      RectPlatform.fromLTRB(0.0, 540.0, 420.0, 700.0),
      RectPlatform.fromLTRB(260.0, 440.0, 380.0, 464.0, isOneWay: true),
      RectPlatform.fromLTRB(480.0, 500.0, 860.0, 700.0),
      RectPlatform.fromLTRB(940.0, 460.0, 1340.0, 700.0),
      RectPlatform.fromLTRB(1420.0, 500.0, 1900.0, 700.0),
    ],
    crushers: const [
      CrusherTrap(id: 'cr_6_1', x: 590.0, topY: 160.0, bottomY: 435.0, cycleSeconds: 2.6),
      CrusherTrap(id: 'cr_6_2', x: 1080.0, topY: 140.0, bottomY: 395.0, cycleSeconds: 2.3, phaseOffset: 1.0),
    ],
    crates: const [
      PushableCrate(id: 'crate_6_1', position: BounceVec2(260.0, 502.0)),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_6_1',
        position: const BounceVec2(980.0, 420.0),
        triggerZone: RectPlatform.fromLTRB(950.0, 360.0, 1010.0, 460.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_6_1', position: BounceVec2(320.0, 460.0)),
      BounceCollectible(id: 'c_6_2', position: BounceVec2(630.0, 440.0)),
      BounceCollectible(id: 'c_6_3', position: BounceVec2(1120.0, 400.0)),
      BounceCollectible(id: 'c_6_bonus', position: BounceVec2(1580.0, 380.0)),
      BounceCollectible(id: 'coin_6_1', position: BounceVec2(520.0, 450.0), type: CollectibleType.coin),
    ],
  );
}

BounceLevelData createLevel7() {
  return BounceLevelData(
    levelNumber: 7,
    name: 'Crate Bridge',
    description: 'Push wooden crates and ride moving platforms over gaps.',
    themeType: BounceThemeType.meadow,
    width: 2050.0,
    height: 720.0,
    spawnPoint: const BounceVec2(90.0, 480.0),
    exitPortal: const BounceExitPortal(position: BounceVec2(1940.0, 420.0)),
    platforms: [
      RectPlatform.fromLTRB(0.0, 540.0, 480.0, 720.0),
      RectPlatform.fromLTRB(760.0, 480.0, 1220.0, 720.0),
      RectPlatform.fromLTRB(980.0, 370.0, 1140.0, 394.0, isOneWay: true),
      RectPlatform.fromLTRB(1520.0, 460.0, 2050.0, 720.0),
      RectPlatform.fromLTRB(1620.0, 380.0, 1740.0, 404.0, isOneWay: true),
    ],
    movingPlatforms: const [
      MovingPlatform(id: 'mp_7_1', start: BounceVec2(520.0, 500.0), end: BounceVec2(650.0, 500.0), width: 96.0, speed: 65.0),
      MovingPlatform(id: 'mp_7_2', start: BounceVec2(1270.0, 470.0), end: BounceVec2(1400.0, 470.0), width: 96.0, speed: 72.0),
    ],
    crates: const [
      PushableCrate(id: 'crate_7_1', position: BounceVec2(300.0, 502.0)),
      PushableCrate(id: 'crate_7_2', position: BounceVec2(920.0, 442.0)),
    ],
    enemies: const [
      BounceEnemy(id: 'en_7_1', kind: BounceEnemyKind.angryCrate, start: BounceVec2(980.0, 460.0), end: BounceVec2(1170.0, 460.0), speed: 60.0),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_7_1',
        position: const BounceVec2(800.0, 440.0),
        triggerZone: RectPlatform.fromLTRB(770.0, 380.0, 830.0, 480.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_7_1', position: BounceVec2(580.0, 430.0)),
      BounceCollectible(id: 'c_7_2', position: BounceVec2(1050.0, 390.0)),
      BounceCollectible(id: 'c_7_3', position: BounceVec2(1340.0, 400.0)),
      BounceCollectible(id: 'c_7_bonus', position: BounceVec2(1680.0, 350.0)),
    ],
  );
}

BounceLevelData createLevel8() {
  return BounceLevelData(
    levelNumber: 8,
    name: 'Jungle Ambush',
    description: 'Watch out for patrolling bees and floor spikes.',
    themeType: BounceThemeType.meadow,
    width: 2100.0,
    height: 720.0,
    spawnPoint: const BounceVec2(90.0, 500.0),
    exitPortal: const BounceExitPortal(position: BounceVec2(1980.0, 440.0)),
    platforms: [
      RectPlatform.fromLTRB(0.0, 560.0, 460.0, 720.0),
      RectPlatform.fromLTRB(540.0, 520.0, 980.0, 720.0),
      RectPlatform.springboard(880.0, 502.0, 960.0, 520.0),
      RectPlatform.fromLTRB(1060.0, 420.0, 1480.0, 720.0),
      RectPlatform.fromLTRB(1560.0, 480.0, 2100.0, 720.0),
    ],
    hazards: [
      BounceHazard.spikes(id: 'hz_8_1', left: 660.0, top: 500.0, width: 70.0, height: 20.0),
      BounceHazard.spikes(id: 'hz_8_2', left: 1680.0, top: 460.0, width: 80.0, height: 20.0),
    ],
    enemies: const [
      BounceEnemy(id: 'en_8_bee1', kind: BounceEnemyKind.bee, start: BounceVec2(560.0, 410.0), end: BounceVec2(760.0, 410.0), size: 32.0, speed: 68.0),
      BounceEnemy(id: 'en_8_crate', kind: BounceEnemyKind.angryCrate, start: BounceVec2(1140.0, 400.0), end: BounceVec2(1400.0, 400.0), speed: 64.0),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_8_1',
        position: const BounceVec2(1100.0, 380.0),
        triggerZone: RectPlatform.fromLTRB(1070.0, 320.0, 1130.0, 420.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_8_1', position: BounceVec2(690.0, 430.0)),
      BounceCollectible(id: 'c_8_2', position: BounceVec2(1260.0, 340.0)),
      BounceCollectible(id: 'c_8_3', position: BounceVec2(1720.0, 390.0)),
      BounceCollectible(id: 'c_8_bonus', position: BounceVec2(920.0, 310.0)),
    ],
  );
}

BounceLevelData createLevel9() {
  return BounceLevelData(
    levelNumber: 9,
    name: 'Seesaw Canyon',
    description: 'Balance across physics-driven wooden seesaws.',
    themeType: BounceThemeType.meadow,
    width: 2200.0,
    height: 740.0,
    spawnPoint: const BounceVec2(90.0, 480.0),
    exitPortal: const BounceExitPortal(position: BounceVec2(2080.0, 440.0)),
    platforms: [
      RectPlatform.fromLTRB(0.0, 540.0, 420.0, 740.0),
      RectPlatform.fromLTRB(700.0, 510.0, 1060.0, 740.0),
      RectPlatform.fromLTRB(820.0, 410.0, 940.0, 434.0, isOneWay: true),
      RectPlatform.fromLTRB(1360.0, 490.0, 1680.0, 740.0),
      RectPlatform.fromLTRB(1760.0, 480.0, 2200.0, 740.0),
    ],
    seesaws: const [
      SeesawPlatform(id: 'sw_9_1', pivot: BounceVec2(560.0, 520.0), halfLength: 78.0),
      SeesawPlatform(id: 'sw_9_2', pivot: BounceVec2(1210.0, 495.0), halfLength: 78.0),
    ],
    enemies: const [
      BounceEnemy(id: 'en_9_bee', kind: BounceEnemyKind.bee, start: BounceVec2(1420.0, 390.0), end: BounceVec2(1620.0, 390.0), size: 32.0, speed: 70.0),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_9_1',
        position: const BounceVec2(1000.0, 470.0),
        triggerZone: RectPlatform.fromLTRB(970.0, 410.0, 1030.0, 510.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_9_1', position: BounceVec2(560.0, 440.0)),
      BounceCollectible(id: 'c_9_2', position: BounceVec2(1210.0, 415.0)),
      BounceCollectible(id: 'c_9_3', position: BounceVec2(1880.0, 420.0)),
      BounceCollectible(id: 'c_9_bonus', position: BounceVec2(880.0, 380.0)),
    ],
  );
}

BounceLevelData createLevel10() {
  return BounceLevelData(
    levelNumber: 10,
    name: 'Rope Canopy',
    description: 'Leap across swinging rope platforms high above the water.',
    themeType: BounceThemeType.meadow,
    width: 2250.0,
    height: 740.0,
    spawnPoint: const BounceVec2(90.0, 480.0),
    exitPortal: const BounceExitPortal(position: BounceVec2(2130.0, 440.0)),
    platforms: [
      RectPlatform.fromLTRB(0.0, 540.0, 400.0, 740.0),
      RectPlatform.fromLTRB(760.0, 510.0, 1120.0, 740.0),
      RectPlatform.fromLTRB(880.0, 390.0, 1000.0, 414.0, isOneWay: true),
      RectPlatform.fromLTRB(1520.0, 490.0, 2250.0, 740.0),
      RectPlatform.fromLTRB(1840.0, 390.0, 1960.0, 414.0, isOneWay: true),
    ],
    swingingPlatforms: const [
      SwingingPlatform(id: 'sp_10_1', anchor: BounceVec2(580.0, 290.0), ropeLength: 175.0, width: 96.0),
      SwingingPlatform(id: 'sp_10_2', anchor: BounceVec2(1320.0, 270.0), ropeLength: 175.0, width: 96.0, phaseOffset: 1.2),
    ],
    crushers: const [
      CrusherTrap(id: 'cr_10_1', x: 1740.0, topY: 160.0, bottomY: 425.0, cycleSeconds: 2.3),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_10_1',
        position: const BounceVec2(940.0, 470.0),
        triggerZone: RectPlatform.fromLTRB(910.0, 410.0, 970.0, 510.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_10_1', position: BounceVec2(580.0, 400.0)),
      BounceCollectible(id: 'c_10_2', position: BounceVec2(1320.0, 380.0)),
      BounceCollectible(id: 'c_10_3', position: BounceVec2(1900.0, 430.0)),
      BounceCollectible(id: 'c_10_bonus', position: BounceVec2(940.0, 360.0)),
      BounceCollectible(id: 'coin_10_1', position: BounceVec2(1620.0, 440.0), type: CollectibleType.coin),
    ],
  );
}

BounceLevelData createLevel11() {
  return BounceLevelData(
    levelNumber: 11,
    name: 'Spinner Ruins',
    description: 'Navigate past rotating wooden crosses and stone guardians.',
    themeType: BounceThemeType.meadow,
    width: 2300.0,
    height: 740.0,
    spawnPoint: const BounceVec2(90.0, 480.0),
    exitPortal: const BounceExitPortal(position: BounceVec2(2180.0, 430.0)),
    platforms: [
      RectPlatform.fromLTRB(0.0, 540.0, 520.0, 740.0),
      RectPlatform.fromLTRB(600.0, 500.0, 1140.0, 740.0),
      RectPlatform.fromLTRB(780.0, 380.0, 900.0, 404.0, isOneWay: true),
      RectPlatform.fromLTRB(1220.0, 470.0, 1740.0, 740.0),
      RectPlatform.fromLTRB(1820.0, 470.0, 2300.0, 740.0),
    ],
    spinners: const [
      RotatingSpinner(id: 'spin_11_1', center: BounceVec2(840.0, 440.0), armLength: 56.0, angularSpeed: 1.6),
      RotatingSpinner(id: 'spin_11_2', center: BounceVec2(1480.0, 410.0), armLength: 58.0, angularSpeed: -1.8),
    ],
    enemies: const [
      BounceEnemy(id: 'en_11_tiki', kind: BounceEnemyKind.tiki, start: BounceVec2(1880.0, 450.0), end: BounceVec2(2060.0, 450.0), speed: 72.0),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_11_1',
        position: const BounceVec2(1260.0, 430.0),
        triggerZone: RectPlatform.fromLTRB(1230.0, 370.0, 1290.0, 470.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_11_1', position: BounceVec2(840.0, 350.0)),
      BounceCollectible(id: 'c_11_2', position: BounceVec2(1480.0, 320.0)),
      BounceCollectible(id: 'c_11_3', position: BounceVec2(1980.0, 380.0)),
      BounceCollectible(id: 'c_11_bonus', position: BounceVec2(640.0, 420.0)),
    ],
  );
}

BounceLevelData createLevel12() {
  return BounceLevelData(
    levelNumber: 12,
    name: 'Crumble Pass',
    description: 'Sprint across collapsing stone ledges and dodge falling blocks.',
    themeType: BounceThemeType.meadow,
    width: 2350.0,
    height: 750.0,
    spawnPoint: const BounceVec2(90.0, 480.0),
    exitPortal: const BounceExitPortal(position: BounceVec2(2230.0, 440.0)),
    platforms: [
      RectPlatform.fromLTRB(0.0, 540.0, 420.0, 750.0),
      RectPlatform.fromLTRB(920.0, 520.0, 1400.0, 750.0),
      RectPlatform.fromLTRB(1080.0, 410.0, 1200.0, 434.0, isOneWay: true),
      RectPlatform.fromLTRB(1760.0, 480.0, 2350.0, 750.0),
      RectPlatform.fromLTRB(1880.0, 380.0, 2000.0, 404.0, isOneWay: true),
    ],
    collapsingPlatforms: const [
      CollapsingPlatform(id: 'col_12_1', left: 490.0, top: 530.0, width: 96.0),
      CollapsingPlatform(id: 'col_12_2', left: 690.0, top: 520.0, width: 96.0),
      CollapsingPlatform(id: 'col_12_3', left: 1500.0, top: 500.0, width: 100.0),
    ],
    fallingBlocks: const [
      FallingBlock(id: 'fb_12_1', left: 1120.0, startTop: 280.0, maxFallDistance: 196.0),
      FallingBlock(id: 'fb_12_2', left: 1920.0, startTop: 240.0, maxFallDistance: 196.0),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_12_1',
        position: const BounceVec2(960.0, 480.0),
        triggerZone: RectPlatform.fromLTRB(930.0, 420.0, 990.0, 520.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_12_1', position: BounceVec2(540.0, 470.0)),
      BounceCollectible(id: 'c_12_2', position: BounceVec2(1140.0, 450.0)),
      BounceCollectible(id: 'c_12_3', position: BounceVec2(1550.0, 440.0)),
      BounceCollectible(id: 'c_12_bonus', position: BounceVec2(1940.0, 410.0)),
    ],
  );
}

BounceLevelData createLevel13() => _buildAdvancedStage(
      levelNumber: 13,
      name: 'Twin Traps',
      description: 'Combine moving platforms with rhythmic hanging crushers.',
      hasWaterfalls: false,
      crusherSpeed: 2.2,
      spinnerSpeed: 1.7,
    );

BounceLevelData createLevel14() => _buildAdvancedStage(
      levelNumber: 14,
      name: 'Skyway Gap',
      description: 'Cross narrow moving platforms suspended above deep gaps.',
      hasWaterfalls: true,
      crusherSpeed: 2.0,
      spinnerSpeed: -1.9,
      narrowPlatforms: true,
    );

BounceLevelData createLevel15() => _buildAdvancedStage(
      levelNumber: 15,
      name: 'Guardian Gauntlet',
      description: 'Seesaws, flying bees, and ancient tikis guard the valley.',
      hasWaterfalls: true,
      crusherSpeed: 1.9,
      spinnerSpeed: 2.0,
      addSeesawEnemies: true,
    );

BounceLevelData createLevel16() => _buildAdvancedStage(
      levelNumber: 16,
      name: 'Tide & Timber',
      description: 'Time swinging ropes and collapsing ledges over waterfalls.',
      hasWaterfalls: true,
      crusherSpeed: 1.85,
      spinnerSpeed: -2.1,
      narrowPlatforms: true,
      addSeesawEnemies: true,
    );

BounceLevelData createLevel17() => _buildMasterStage(
      levelNumber: 17,
      name: 'Crusher Gauntlet',
      description: 'Master challenge: rapid crushers and narrow ledges.',
      intensity: 1.0,
    );

BounceLevelData createLevel18() => _buildMasterStage(
      levelNumber: 18,
      name: 'Pendulum Gorge',
      description: 'Master challenge: chained swinging ropes and spinners.',
      intensity: 1.15,
    );

BounceLevelData createLevel19() => _buildMasterStage(
      levelNumber: 19,
      name: 'Ancient Trials',
      description: 'Master challenge: collapsing bridges, falling blocks & tikis.',
      intensity: 1.25,
    );

BounceLevelData createLevel20() => _buildMasterStage(
      levelNumber: 20,
      name: 'Roll Quest Finale',
      description: 'The ultimate test combining every obstacle in the adventure!',
      intensity: 1.35,
    );

BounceLevelData _buildAdvancedStage({
  required int levelNumber,
  required String name,
  required String description,
  required bool hasWaterfalls,
  required double crusherSpeed,
  required double spinnerSpeed,
  bool narrowPlatforms = false,
  bool addSeesawEnemies = false,
}) {
  final platW = narrowPlatforms ? 220.0 : 280.0;
  return BounceLevelData(
    levelNumber: levelNumber,
    name: name,
    description: description,
    themeType: BounceThemeType.meadow,
    width: 2450.0,
    height: 750.0,
    spawnPoint: const BounceVec2(90.0, 480.0),
    exitPortal: const BounceExitPortal(position: BounceVec2(2320.0, 420.0)),
    hasWaterfalls: hasWaterfalls,
    platforms: [
      RectPlatform.fromLTRB(0.0, 540.0, 380.0, 750.0),
      RectPlatform.fromLTRB(640.0, 500.0, 640.0 + platW, 750.0),
      RectPlatform.fromLTRB(1280.0, 480.0, 1280.0 + platW, 750.0),
      RectPlatform.fromLTRB(1360.0, 345.0, 1480.0, 369.0, isOneWay: true),
      RectPlatform.fromLTRB(1940.0, 460.0, 2450.0, 750.0),
    ],
    movingPlatforms: [
      MovingPlatform(id: 'mp_$levelNumber', start: const BounceVec2(430.0, 515.0), end: const BounceVec2(540.0, 495.0), width: 88.0, speed: 75.0),
    ],
    seesaws: [
      SeesawPlatform(id: 'sw_$levelNumber', pivot: const BounceVec2(1080.0, 495.0), halfLength: 74.0),
    ],
    swingingPlatforms: [
      SwingingPlatform(id: 'sp_$levelNumber', anchor: const BounceVec2(1740.0, 260.0), ropeLength: 175.0, width: 90.0),
    ],
    crushers: [
      CrusherTrap(id: 'cr_$levelNumber', x: 720.0, topY: 160.0, bottomY: 435.0, cycleSeconds: crusherSpeed),
    ],
    spinners: [
      RotatingSpinner(id: 'spin_$levelNumber', center: const BounceVec2(1420.0, 410.0), armLength: 54.0, angularSpeed: spinnerSpeed),
    ],
    enemies: [
      BounceEnemy(id: 'en_bee_$levelNumber', kind: BounceEnemyKind.bee, start: BounceVec2(1000.0, addSeesawEnemies ? 395.0 : 350.0), end: BounceVec2(1180.0, addSeesawEnemies ? 395.0 : 350.0), size: 30.0, speed: 74.0),
      BounceEnemy(id: 'en_tiki_$levelNumber', kind: BounceEnemyKind.tiki, start: const BounceVec2(2020.0, 440.0), end: const BounceVec2(2200.0, 440.0), speed: 74.0),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_${levelNumber}_1',
        position: const BounceVec2(1320.0, 440.0),
        triggerZone: RectPlatform.fromLTRB(1290.0, 380.0, 1350.0, 480.0),
      ),
    ],
    collectibles: [
      BounceCollectible(id: 'c_${levelNumber}_1', position: const BounceVec2(485.0, 445.0)),
      BounceCollectible(id: 'c_${levelNumber}_2', position: const BounceVec2(1080.0, 415.0)),
      BounceCollectible(id: 'c_${levelNumber}_3', position: const BounceVec2(1740.0, 370.0)),
      BounceCollectible(id: 'c_${levelNumber}_bonus', position: const BounceVec2(1420.0, 315.0)),
      BounceCollectible(id: 'coin_${levelNumber}_1', position: const BounceVec2(2090.0, 390.0), type: CollectibleType.coin),
    ],
  );
}

BounceLevelData _buildMasterStage({
  required int levelNumber,
  required String name,
  required String description,
  required double intensity,
}) {
  return BounceLevelData(
    levelNumber: levelNumber,
    name: name,
    description: description,
    themeType: BounceThemeType.meadow,
    width: 2700.0,
    height: 760.0,
    spawnPoint: const BounceVec2(90.0, 480.0),
    exitPortal: const BounceExitPortal(position: BounceVec2(2570.0, 400.0)),
    hasWaterfalls: true,
    platforms: [
      RectPlatform.fromLTRB(0.0, 540.0, 360.0, 760.0),
      RectPlatform.fromLTRB(860.0, 500.0, 1220.0, 760.0),
      RectPlatform.fromLTRB(1720.0, 470.0, 2040.0, 760.0),
      RectPlatform.fromLTRB(1820.0, 335.0, 1940.0, 359.0, isOneWay: true),
      RectPlatform.fromLTRB(2260.0, 440.0, 2700.0, 760.0),
    ],
    movingPlatforms: [
      MovingPlatform(id: 'mp_${levelNumber}_1', start: const BounceVec2(410.0, 520.0), end: const BounceVec2(530.0, 500.0), width: 84.0, speed: 78.0 * intensity),
      MovingPlatform(id: 'mp_${levelNumber}_2', start: const BounceVec2(2090.0, 455.0), end: const BounceVec2(2180.0, 435.0), width: 80.0, speed: 80.0 * intensity),
    ],
    collapsingPlatforms: [
      CollapsingPlatform(id: 'col_${levelNumber}_1', left: 660.0, top: 510.0, width: 88.0),
    ],
    seesaws: [
      SeesawPlatform(id: 'sw_${levelNumber}_1', pivot: const BounceVec2(1470.0, 485.0), halfLength: 74.0),
    ],
    swingingPlatforms: [
      SwingingPlatform(id: 'sp_${levelNumber}_1', anchor: const BounceVec2(1620.0, 260.0), ropeLength: 175.0, width: 86.0),
    ],
    crushers: [
      CrusherTrap(id: 'cr_${levelNumber}_1', x: 960.0, topY: 160.0, bottomY: 435.0, cycleSeconds: (2.2 / intensity).clamp(1.5, 2.4)),
    ],
    spinners: [
      RotatingSpinner(id: 'spin_${levelNumber}_1', center: const BounceVec2(1880.0, 405.0), armLength: 54.0, angularSpeed: 1.8 * intensity),
    ],
    fallingBlocks: [
      FallingBlock(id: 'fb_${levelNumber}_1', left: 2380.0, startTop: 210.0, maxFallDistance: 185.0),
    ],
    enemies: [
      BounceEnemy(id: 'en_bee_${levelNumber}_1', kind: BounceEnemyKind.bee, start: const BounceVec2(1320.0, 380.0), end: const BounceVec2(1540.0, 380.0), size: 30.0, speed: 76.0 * intensity),
      BounceEnemy(id: 'en_crate_${levelNumber}_1', kind: BounceEnemyKind.angryCrate, start: const BounceVec2(1040.0, 480.0), end: const BounceVec2(1180.0, 480.0), speed: 68.0 * intensity),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_${levelNumber}_1',
        position: const BounceVec2(900.0, 460.0),
        triggerZone: RectPlatform.fromLTRB(870.0, 400.0, 930.0, 500.0),
      ),
      BounceCheckpoint(
        id: 'cp_${levelNumber}_2',
        position: const BounceVec2(1760.0, 430.0),
        triggerZone: RectPlatform.fromLTRB(1730.0, 370.0, 1790.0, 470.0),
      ),
    ],
    collectibles: [
      BounceCollectible(id: 'c_${levelNumber}_1', position: const BounceVec2(480.0, 445.0)),
      BounceCollectible(id: 'c_${levelNumber}_2', position: const BounceVec2(1470.0, 405.0)),
      BounceCollectible(id: 'c_${levelNumber}_3', position: const BounceVec2(2130.0, 380.0)),
      BounceCollectible(id: 'c_${levelNumber}_bonus', position: const BounceVec2(1880.0, 305.0)),
      BounceCollectible(id: 'coin_${levelNumber}_1', position: const BounceVec2(705.0, 450.0), type: CollectibleType.coin),
    ],
  );
}
