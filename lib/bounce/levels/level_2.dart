import '../bounce_vec2.dart';
import '../models/bounce_models.dart';
import '../models/bounce_theme.dart';
import '../models/level_data.dart';

/// Level 2: Springboard Heights
/// Features bouncy springboards, elevated chasms, one-way ledges, and momentum leaps.
BounceLevelData createLevel2() {
  return BounceLevelData(
    levelNumber: 2,
    name: 'Springboard Heights',
    description: 'Master momentum and clear wide chasms with energetic springboards.',
    themeType: BounceThemeType.heights,
    width: 2000.0,
    height: 700.0,
    spawnPoint: const BounceVec2(80.0, 550.0),
    exitPortal: const BounceExitPortal(
      position: BounceVec2(1920.0, 390.0),
      radius: 26.0,
    ),
    platforms: [
      // Boundaries
      RectPlatform.fromLTRB(-20.0, 0.0, 0.0, 700.0),
      RectPlatform.fromLTRB(2000.0, 0.0, 2020.0, 700.0),

      // Starting ground
      RectPlatform.fromLTRB(0.0, 600.0, 320.0, 700.0),

      // Ascending stepped ledges
      RectPlatform.fromLTRB(380.0, 540.0, 520.0, 700.0),
      RectPlatform.fromLTRB(600.0, 470.0, 740.0, 700.0),

      // Springboard 1: on step 2, vaulting the ball up to the mid plateau
      RectPlatform.springboard(660.0, 455.0, 740.0, 470.0),

      // Mid plateau with checkpoint
      RectPlatform.fromLTRB(840.0, 420.0, 1140.0, 700.0),

      // Springboard 2: at edge of mid plateau launching across the first chasm
      RectPlatform.springboard(1060.0, 405.0, 1140.0, 420.0),

      // Chasm pillar 1
      RectPlatform.fromLTRB(1240.0, 460.0, 1360.0, 700.0),

      // Springboard 3: lower chasm rescue trampoline between pillar 1 and 2
      RectPlatform.springboard(1375.0, 560.0, 1445.0, 580.0),

      // Chasm pillar 2
      RectPlatform.fromLTRB(1460.0, 400.0, 1580.0, 700.0),

      // One-way elevated ledge between pillar 2 and 3
      RectPlatform.fromLTRB(1595.0, 375.0, 1665.0, 390.0, isOneWay: true),

      // Chasm pillar 3
      RectPlatform.fromLTRB(1680.0, 350.0, 1800.0, 700.0),

      // Exit goal platform
      RectPlatform.fromLTRB(1860.0, 450.0, 2000.0, 700.0),
    ],
    checkpoints: [
      BounceCheckpoint(
        id: 'cp_2_1',
        position: const BounceVec2(920.0, 370.0),
        triggerZone: RectPlatform.fromLTRB(890.0, 300.0, 950.0, 420.0),
      ),
    ],
    collectibles: const [
      BounceCollectible(id: 'c_2_1', position: BounceVec2(450.0, 480.0)),
      BounceCollectible(id: 'c_2_2', position: BounceVec2(1000.0, 350.0)),
      BounceCollectible(id: 'c_2_3', position: BounceVec2(1740.0, 290.0)),
      BounceCollectible(id: 'c_2_bonus', position: BounceVec2(1100.0, 210.0)),
      BounceCollectible(id: 'coin_2_1', position: BounceVec2(720.0, 390.0), type: CollectibleType.coin),
      BounceCollectible(id: 'coin_2_2', position: BounceVec2(1380.0, 320.0), type: CollectibleType.coin),
    ],
    hazards: const [],
    seesaws: const [
      SeesawPlatform(id: 'sw_2_1', pivot: BounceVec2(720.0, 440.0), halfLength: 74.0),
    ],
    swingingPlatforms: const [
      SwingingPlatform(id: 'swing_2_1', anchor: BounceVec2(1380.0, 210.0), ropeLength: 135.0),
    ],
    crates: const [
      PushableCrate(id: 'crate_2_1', position: BounceVec2(1540.0, 280.0)),
    ],
    enemies: const [
      BounceEnemy(
        id: 'en_2_bee',
        kind: BounceEnemyKind.bee,
        start: BounceVec2(820.0, 350.0),
        end: BounceVec2(960.0, 350.0),
        size: 30.0,
        speed: 62.0,
      ),
    ],
  );
}
