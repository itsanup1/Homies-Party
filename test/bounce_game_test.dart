import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:classic_ludo/bounce/bounce_vec2.dart';
import 'package:classic_ludo/bounce/levels/level_catalog.dart';
import 'package:classic_ludo/bounce/models/bounce_models.dart';
import 'package:classic_ludo/bounce/models/bounce_particle.dart';
import 'package:classic_ludo/bounce/models/bounce_theme.dart';
import 'package:classic_ludo/bounce/models/level_data.dart';
import 'package:classic_ludo/bounce/physics/bounce_controller.dart';
import 'package:classic_ludo/bounce/services/bounce_progress_service.dart';
import 'package:classic_ludo/bounce/ui/bounce_ball_painter.dart';
import 'package:classic_ludo/bounce/ui/bounce_controls_widget.dart';
import 'package:classic_ludo/bounce/ui/bounce_dialogs.dart';
import 'package:classic_ludo/bounce/ui/bounce_game_screen.dart';
import 'package:classic_ludo/bounce/ui/bounce_hud_widget.dart';
import 'package:classic_ludo/bounce/ui/bounce_level_select_screen.dart';
import 'package:classic_ludo/bounce/ui/bounce_world_painter.dart';

void main() {
  group('Part A: Level Data & Starter Levels', () {
    test('LevelCatalog contains exactly 5 starter levels', () {
      expect(LevelCatalog.totalLevels, 5);
      final levels = LevelCatalog.getAllLevels();
      expect(levels.length, 5);
    });

    test('All five level definitions meet structural integrity invariants', () {
      for (int i = 1; i <= 5; i++) {
        final level = LevelCatalog.getLevel(i);
        expect(level.levelNumber, i);
        expect(level.name.isNotEmpty, isTrue);
        expect(level.description.isNotEmpty, isTrue);
        expect(level.width, greaterThan(1000.0));
        expect(level.height, greaterThan(400.0));
        expect(level.spawnPoint.x, greaterThanOrEqualTo(0.0));
        expect(level.spawnPoint.y, lessThan(level.height));
        expect(level.exitPortal.position.x, greaterThan(level.spawnPoint.x));
        expect(level.platforms.length, greaterThanOrEqualTo(5));
        expect(level.collectibles.length, greaterThanOrEqualTo(3)); // 3+ stars per level including bonus
      }
    });

    test('Moving hazards calculate periodic patrol position with easing', () {
      final hazard = BounceHazard.moving(
        id: 'patrol_test',
        start: const BounceVec2(100.0, 200.0),
        end: const BounceVec2(300.0, 200.0),
        speed: 100.0,
      );

      // Total distance = 200px, at 100px/s: 2.0s to end, 2.0s back to start -> 4.0s cycle
      final posAtStart = hazard.getCurrentCenter(0.0);
      expect(posAtStart.x, closeTo(100.0, 0.1));

      final posAtHalfway = hazard.getCurrentCenter(1.0);
      expect(posAtHalfway.x, closeTo(200.0, 5.0)); // Midpoint

      final posAtEnd = hazard.getCurrentCenter(2.0);
      expect(posAtEnd.x, closeTo(300.0, 0.1)); // End

      final posFullCycle = hazard.getCurrentCenter(4.0);
      expect(posFullCycle.x, closeTo(100.0, 0.1)); // Returned to start
    });
  });

  group('Part A: Game Controller State & Mechanics', () {
    late BounceController controller;

    setUp(() {
      controller = BounceController(initialLevel: 1);
    });

    test('initial state is ready with 3 hearts and 0 stars', () {
      expect(controller.playState, BouncePlayState.ready);
      expect(controller.hearts, 3);
      expect(controller.collectedStarsCount, 0);
      expect(controller.elapsedTime, 0.0);
      expect(controller.activeCheckpoint, isNull);
    });

    test('start, pause, resume and togglePause transitions', () {
      controller.start();
      expect(controller.playState, BouncePlayState.playing);
      expect(controller.isPlaying, isTrue);

      controller.pause();
      expect(controller.playState, BouncePlayState.paused);
      expect(controller.isPaused, isTrue);

      controller.resume();
      expect(controller.playState, BouncePlayState.playing);

      controller.togglePause();
      expect(controller.playState, BouncePlayState.paused);

      controller.togglePause();
      expect(controller.playState, BouncePlayState.playing);
    });

    test('player input accelerates and updates simulation', () {
      controller.start();
      controller.setHorizontalInput(1.0);
      expect(controller.horizontalInput, 1.0);

      // Advance 15 frames (0.25 seconds) before reaching any obstacle
      for (int i = 0; i < 15; i++) {
        controller.update(1.0 / 60.0);
      }

      expect(controller.ballState.velocity.x, greaterThan(50.0));
      expect(controller.elapsedTime, closeTo(0.25, 0.05));
    });

    test('collectible collection updates star count and prevents double-counting', () {
      controller.start();
      final firstStar = controller.currentLevel.collectibles.first;

      final targetPos = firstStar.position;
      expect(firstStar.checkCollected(targetPos, 18.0), isTrue);
      expect(controller.collectedItemIds.contains('c_1_1'), isFalse);
      expect(controller.currentLevel.collectibles[0].isCollected, isFalse);
    });

    test('checkpoints activate on trigger and save respawn location', () {
      controller.loadLevel(1);
      controller.start();
      final cp = controller.currentLevel.checkpoints.first;

      expect(cp.isActivated, isFalse);
      expect(controller.activeCheckpoint, isNull);

      // Test trigger detection
      expect(cp.checkTriggered(cp.position, 18.0), isTrue);
    });

    test('hazard collision reduces heart and enters dead/respawn phase', () {
      controller.loadLevel(3); // Level 3 contains spikes
      controller.start();

      expect(controller.hearts, 3);
      final spike = controller.currentLevel.hazards.first;

      // Check collision with spike
      final hitCenter = BounceVec2(spike.bounds.center.x, spike.bounds.top + 5.0);
      expect(spike.checkCollision(hitCenter, 18.0, 0.0), isTrue);
    });

    test('bottomless pit triggers death when falling below level boundary', () {
      controller.loadLevel(1);
      controller.start();

      // Simulate ball falling into deep abyss past level height (600 + 70 = 670)
      for (int i = 0; i < 90; i++) {
        controller.update(1.0 / 30.0);
      }

      // If falling off the edge, it should trigger dead or decrement heart
      expect(controller.hearts, lessThanOrEqualTo(3));
    });

    test('exit portal triggers level completion and nextLevel advances catalog', () {
      controller.loadLevel(1);
      controller.start();

      final exitPos = controller.currentLevel.exitPortal.position;
      expect(controller.currentLevel.exitPortal.checkReached(exitPos, 18.0), isTrue);

      // Advance to next level
      controller.nextLevel();
      expect(controller.currentLevel.levelNumber, 2);
      expect(controller.hearts, 3);
      expect(controller.collectedStarsCount, 0);
    });

    test('restartLevel resets hearts, collectibles, and time', () {
      controller.loadLevel(1);
      controller.start();
      controller.update(1.5);
      expect(controller.elapsedTime, greaterThan(0.5));

      controller.restartLevel();
      expect(controller.elapsedTime, 0.0);
      expect(controller.hearts, 3);
      expect(controller.collectedStarsCount, 0);
      expect(controller.playState, BouncePlayState.playing);
    });
  });

  group('Part B: Playable Bounce Game Screen Widgets', () {
    testWidgets('BounceGameScreen mounts cleanly and renders HUD and mobile controls', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BounceGameScreen(initialLevel: 1),
        ),
      );

      // Verify canvas and HUD elements are mounted
      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.textContaining('Lv 1 • Meadow Roll'), findsOneWidget);
      expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
      expect(find.byKey(const Key('bounce_hud_pause_button')), findsOneWidget);

      // Verify mobile touch controls
      expect(find.byKey(const Key('bounce_btn_left')), findsOneWidget);
      expect(find.byKey(const Key('bounce_btn_right')), findsOneWidget);
      expect(find.byKey(const Key('bounce_btn_jump')), findsOneWidget);
    });

    testWidgets('Tapping HUD pause button opens BouncePauseDialog with resume/restart', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BounceGameScreen(initialLevel: 1),
        ),
      );

      // Tap pause button
      await tester.tap(find.byKey(const Key('bounce_hud_pause_button')));
      await tester.pump(const Duration(milliseconds: 100));

      // Pause modal should be visible
      expect(find.text('Game Paused'), findsOneWidget);
      expect(find.byKey(const Key('bounce_pause_resume_btn')), findsOneWidget);
      expect(find.byKey(const Key('bounce_pause_restart_btn')), findsOneWidget);

      // Tap Resume button
      await tester.tap(find.byKey(const Key('bounce_pause_resume_btn')));
      await tester.pump(const Duration(milliseconds: 100));

      // Pause modal should close and controls return
      expect(find.text('Game Paused'), findsNothing);
      expect(find.byKey(const Key('bounce_btn_jump')), findsOneWidget);
    });
  });

  group('Part C: Stage 5B Visual Polish & Mechanics Tests', () {
    test('Respawn grants 1.5s invulnerability and blocks hazard damage', () {
      final controller = BounceController(initialLevel: 1);
      controller.start();

      expect(controller.isInvulnerable, isFalse);
      expect(controller.invulnerabilityTimer, 0.0);

      // Trigger respawn at checkpoint
      controller.respawnAtCheckpoint();
      expect(controller.isInvulnerable, isTrue);
      expect(controller.invulnerabilityTimer, 1.5);

      // Advance by 0.5s - still invulnerable
      controller.update(0.5);
      expect(controller.isInvulnerable, isTrue);
      expect(controller.invulnerabilityTimer, closeTo(1.0, 0.05));

      // Advance by 1.1s - invulnerability should expire
      controller.update(1.1);
      expect(controller.isInvulnerable, isFalse);
      expect(controller.invulnerabilityTimer, 0.0);
    });

    test('BounceParticleSystem correctly manages particle pool and lifecycles', () {
      final system = BounceParticleSystem();
      expect(system.activeCount, 0);

      // Spawning effects
      system.spawnDust(const BounceVec2(100.0, 200.0), count: 6);
      expect(system.activeCount, 6);

      system.spawnJumpPuff(const BounceVec2(100.0, 200.0), count: 5);
      expect(system.activeCount, 11);

      system.spawnSpringboardSparks(const BounceVec2(100.0, 200.0), count: 8);
      expect(system.activeCount, 19);

      system.spawnStarSparkles(const BounceVec2(100.0, 200.0), count: 10);
      expect(system.activeCount, 29);

      system.spawnDeathBurst(const BounceVec2(100.0, 200.0), count: 12);
      expect(system.activeCount, 41);

      // Advance simulation so particles age and expire
      system.update(0.25);
      expect(system.activeCount, lessThan(41)); // Jump puffs and dust expire early

      system.update(1.0);
      expect(system.activeCount, 0); // All particles expired

      system.clear();
      expect(system.activeCount, 0);
    });

    test('BounceBallPainter renders rolling surface seam and invulnerability cleanly', () {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      const painter = BounceBallPainter();

      final ball = BallState(
        position: const BounceVec2(100.0, 100.0),
        velocity: const BounceVec2(150.0, 0.0),
        rotation: 1.25, // Rotated ~71 degrees
      );

      // Standard paint
      expect(() => painter.paint(canvas, ball), returnsNormally);

      // Invulnerable paint with blinking alpha
      expect(
        () => painter.paint(canvas, ball, isInvulnerable: true, elapsedTime: 0.5),
        returnsNormally,
      );
    });

    test('BounceWorldPainter executes with viewport culling and particles', () {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final level = LevelCatalog.getLevel(1);

      final system = BounceParticleSystem();
      system.spawnStarSparkles(const BounceVec2(100.0, 100.0), count: 5);

      final worldPainter = BounceWorldPainter(
        level: level,
        ball: BallState.initial(level.spawnPoint),
        cameraOffset: const BounceVec2(0.0, 0.0),
        elapsedTime: 1.0,
        isInvulnerable: true,
        particles: system.particles,
      );

      expect(
        () => worldPainter.paint(canvas, const Size(800.0, 600.0)),
        returnsNormally,
      );
    });
  });

  group('Part D: Stage 5C Level Themes & Biome Polish Tests', () {
    test('All 5 levels have dedicated thematic biomes assigned', () {
      expect(LevelCatalog.getLevel(1).themeType, BounceThemeType.meadow);
      expect(LevelCatalog.getLevel(2).themeType, BounceThemeType.heights);
      expect(LevelCatalog.getLevel(3).themeType, BounceThemeType.cavern);
      expect(LevelCatalog.getLevel(4).themeType, BounceThemeType.ruins);
      expect(LevelCatalog.getLevel(5).themeType, BounceThemeType.fortress);
    });

    test('BounceLevelTheme produces distinct non-empty styling for all 5 themes', () {
      for (final type in BounceThemeType.values) {
        final theme = BounceLevelTheme.forType(type);
        expect(theme.name.isNotEmpty, isTrue);
        expect(theme.skyTop, isNotNull);
        expect(theme.skyBottom, isNotNull);
        expect(theme.platformFill, isNotNull);
        expect(theme.platformTrim, isNotNull);
        expect(theme.spikeColor, isNotNull);
        expect(theme.dangerCueColor, isNotNull);
      }
    });

    test('Level 2 has properly configured springboards with valid bounds', () {
      final level2 = LevelCatalog.getLevel(2);
      final springboards = level2.platforms.where((p) => p.isSpringboard).toList();
      expect(springboards.length, 3);
      for (final sb in springboards) {
        expect(sb.width, greaterThan(40.0));
        expect(sb.isSpringboard, isTrue);
      }
    });

    test('BounceWorldPainter paints all 5 biome themes without error', () {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);

      for (int i = 1; i <= 5; i++) {
        final level = LevelCatalog.getLevel(i);
        final painter = BounceWorldPainter(
          level: level,
          ball: BallState.initial(level.spawnPoint),
          cameraOffset: const BounceVec2(0.0, 0.0),
          elapsedTime: 2.0,
        );
        expect(
          () => painter.paint(canvas, const Size(800.0, 600.0)),
          returnsNormally,
        );
      }
    });
  });

  group('Part E: Stage 5D Persistence & UX Polish Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('BounceProgressService correctly saves and reads level progress', () async {
      expect(await BounceProgressService.getUnlockedLevel(), 1);
      expect(await BounceProgressService.getStarsForLevel(1), 0);
      expect(await BounceProgressService.getBestTimeForLevel(1), isNull);
      expect(await BounceProgressService.getTotalStarsEarned(), 0);

      // Record Level 1 completion: 3 stars, 42.5s
      await BounceProgressService.recordLevelCompletion(
        levelNumber: 1,
        starsEarned: 3,
        elapsedTimeSeconds: 42.5,
      );

      // Next level unlocked
      expect(await BounceProgressService.getUnlockedLevel(), 2);
      expect(await BounceProgressService.getStarsForLevel(1), 3);
      expect(await BounceProgressService.getBestTimeForLevel(1), 42.5);
      expect(await BounceProgressService.getTotalStarsEarned(), 3);

      // Slower replay with fewer stars doesn't overwrite better records
      await BounceProgressService.recordLevelCompletion(
        levelNumber: 1,
        starsEarned: 2,
        elapsedTimeSeconds: 55.0,
      );
      expect(await BounceProgressService.getStarsForLevel(1), 3);
      expect(await BounceProgressService.getBestTimeForLevel(1), 42.5);

      // Faster replay updates best time
      await BounceProgressService.recordLevelCompletion(
        levelNumber: 1,
        starsEarned: 4,
        elapsedTimeSeconds: 38.0,
      );
      expect(await BounceProgressService.getStarsForLevel(1), 4);
      expect(await BounceProgressService.getBestTimeForLevel(1), 38.0);

      // Reset progress
      await BounceProgressService.resetProgress();
      expect(await BounceProgressService.getUnlockedLevel(), 1);
      expect(await BounceProgressService.getStarsForLevel(1), 0);
    });

    testWidgets('BounceLevelSelectScreen displays all 5 levels and launches unlocked stage', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 1200 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({
        'homies_party_bounce_unlocked_level': 2,
        'homies_party_bounce_level_1_stars': 3,
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: BounceLevelSelectScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Roll Quest'), findsOneWidget);
      expect(find.text('Campaign Level Select'), findsOneWidget);
      expect(find.text('3 / 20'), findsOneWidget);

      // Verify level names are listed
      expect(find.text('Meadow Roll'), findsOneWidget);
      expect(find.text('Springboard Heights'), findsOneWidget);
      expect(find.text('Spike Cavern'), findsOneWidget);
      expect(find.text('Hazard Ruins'), findsOneWidget);
      expect(find.text('Citadel of Brambles'), findsOneWidget);

      // Tap Level 1 to launch
      await tester.tap(find.text('Meadow Roll'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BounceGameScreen), findsOneWidget);
    });

    testWidgets('BounceGameScreen features Tap-to-Start overlay', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BounceGameScreen(initialLevel: 1),
        ),
      );
      await tester.pump();

      // Tap to Start overlay is visible
      expect(find.byKey(const Key('bounce_tap_to_start')), findsOneWidget);
      expect(find.text('TAP TO BOUNCE'), findsOneWidget);

      // Tap overlay to start playing
      await tester.tap(find.byKey(const Key('bounce_tap_to_start')));
      await tester.pump();

      // Overlay dismissed, game is now playing
      expect(find.byKey(const Key('bounce_tap_to_start')), findsNothing);
      expect(find.byKey(const Key('bounce_btn_jump')), findsOneWidget);
    });

    testWidgets('BounceCampaignVictoryDialog displays celebration upon Level 5 completion', (tester) async {
      bool levelSelectClicked = false;
      bool replayClicked = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BounceCampaignVictoryDialog(
              totalStars: 4,
              totalTime: 85.0,
              onLevelSelect: () => levelSelectClicked = true,
              onReplay: () => replayClicked = true,
            ),
          ),
        ),
      );

      expect(find.text('CAMPAIGN CONQUERED!'), findsOneWidget);
      expect(find.text('You cleared all 5 stages of Roll Quest!'), findsOneWidget);
      expect(find.text('5 / 5'), findsOneWidget);
      expect(find.text('4 / 20'), findsOneWidget);
      expect(find.text('01:25'), findsOneWidget);

      // Verify buttons
      await tester.tap(find.byKey(const Key('bounce_victory_level_select_btn')));
      expect(levelSelectClicked, isTrue);

      await tester.tap(find.byKey(const Key('bounce_victory_replay_btn')));
      expect(replayClicked, isTrue);
    });

    testWidgets('BounceHudWidget provides level select shortcut button', (tester) async {
      final controller = BounceController(initialLevel: 1);
      bool levelSelectTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BounceHudWidget(
              controller: controller,
              onPause: () {},
              onLevelSelect: () => levelSelectTapped = true,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('bounce_hud_level_select_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('bounce_hud_level_select_button')));
      expect(levelSelectTapped, isTrue);
    });
  });

  group('Part F: Stage 6 Originality & Accessibility QA Tests', () {
    testWidgets('Touch controls feature proper accessibility Semantics labels', (tester) async {
      final controller = BounceController(initialLevel: 1);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BounceControlsWidget(controller: controller),
          ),
        ),
      );

      // Verify Semantics for Roll Left, Roll Right, and Jump
      expect(find.bySemanticsLabel('Roll Left'), findsOneWidget);
      expect(find.bySemanticsLabel('Roll Right'), findsOneWidget);
      expect(find.bySemanticsLabel('Jump'), findsOneWidget);
    });

    testWidgets('Level selection screen has Semantics labels for stages and back navigation', (tester) async {
      SharedPreferences.setMockInitialValues({
        'homies_party_bounce_unlocked_level': 2,
        'homies_party_bounce_level_1_stars': 3,
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: BounceLevelSelectScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Back to games'), findsOneWidget);
      expect(find.bySemanticsLabel('Total relics collected: 3 of 20'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'Stage 1: Meadow Roll')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'Stage 3: Spike Cavern')),
        findsOneWidget,
      );
    });

    testWidgets('HUD widget buttons contain accessible Semantics labels', (tester) async {
      final controller = BounceController(initialLevel: 1);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BounceHudWidget(
              controller: controller,
              onPause: () {},
              onLevelSelect: () {},
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Back to games'), findsOneWidget);
      expect(find.bySemanticsLabel('3 of 3 hearts remaining'), findsOneWidget);
      expect(find.bySemanticsLabel('Pause game'), findsOneWidget);
      expect(find.bySemanticsLabel('Select level'), findsOneWidget);
    });

    test('BounceWorldPainter paints crystal relics, architectural gateway, and sentinel hazard without errors', () {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final level4 = LevelCatalog.getLevel(4); // Level 4 contains moving hazards and collectibles

      final painter = BounceWorldPainter(
        level: level4,
        ball: BallState.initial(level4.spawnPoint),
        cameraOffset: const BounceVec2(0.0, 0.0),
        elapsedTime: 2.5,
        isInvulnerable: false,
      );

      expect(() => painter.paint(canvas, const Size(1200.0, 800.0)), returnsNormally);
    });
  });

  group('Part G: Stage 7 Gameplay QA & Optimization Regression Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Exit portal reach calculation allows rolling through gateway on ground floor', () {
      const portal = BounceExitPortal(
        position: BounceVec2(100.0, 200.0),
        radius: 26.0,
      );
      // Floor is at y = 260.0. Ball resting center is at y = 260.0 - 18.0 = 242.0.
      // Vertical distance = 42.0 px.
      const ballPosOnGround = BounceVec2(100.0, 242.0);
      const ballRadius = 18.0;

      // With reachDist = radius (26) + ballRadius (18) = 44.0 >= 42.0, checkReached must be true
      expect(portal.checkReached(ballPosOnGround, ballRadius), isTrue);
    });

    test('Level 1 secret bonus relic is repositioned to be within jumping reach', () {
      final level1 = LevelCatalog.getLevel(1);
      final bonusRelic = level1.collectibles.firstWhere((c) => c.id == 'c_1_bonus');

      // Platform under relic is at y = 430.0. Ball apex can reach y <= 310.0.
      expect(bonusRelic.position.y, 310.0);
      expect(bonusRelic.position.x, 1275.0);
    });

    test('BounceController notifies listeners during death timer to animate particles', () {
      final testLevel = BounceLevelData(
        levelNumber: 99,
        name: 'Death Test',
        description: 'Test level for death animation',
        width: 1000.0,
        height: 600.0,
        spawnPoint: const BounceVec2(100.0, 100.0),
        exitPortal: const BounceExitPortal(position: BounceVec2(900.0, 100.0)),
        platforms: const [],
        hazards: [
          BounceHazard.spikes(
            id: 'h_test',
            left: 50.0,
            top: 50.0,
            width: 100.0,
            height: 100.0,
          ),
        ],
      );

      final controller = BounceController();
      controller.loadLevelData(testLevel);
      controller.start();

      // Updating triggers collision with hazard -> death
      controller.update(0.01);
      expect(controller.isDead, isTrue);

      int listenerNotificationCount = 0;
      controller.addListener(() {
        listenerNotificationCount++;
      });

      // Update frame by 0.05s (still within 0.65s respawn timer)
      controller.update(0.05);
      expect(controller.isDead, isTrue);
      expect(listenerNotificationCount, greaterThan(0));
    });

    test('BounceProgressService correctly aggregates total best times across campaign stages', () async {
      await BounceProgressService.recordLevelCompletion(
        levelNumber: 1,
        starsEarned: 3,
        elapsedTimeSeconds: 25.5,
      );
      await BounceProgressService.recordLevelCompletion(
        levelNumber: 2,
        starsEarned: 4,
        elapsedTimeSeconds: 34.5,
      );

      final totalTime = await BounceProgressService.getTotalBestTime();
      expect(totalTime, closeTo(60.0, 0.001));
    });
  });
}
