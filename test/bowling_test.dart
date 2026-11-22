import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:classic_ludo/catalog/game_catalog.dart';
import 'package:classic_ludo/bowling/ai/bowling_ai.dart';
import 'package:classic_ludo/bowling/bowling_config.dart';
import 'package:classic_ludo/bowling/logic/bowling_scoring.dart';
import 'package:classic_ludo/bowling/models/bowling_models.dart';
import 'package:classic_ludo/bowling/physics/bowling_physics.dart';
import 'package:classic_ludo/bowling/ui/bowling_game_screen.dart';
import 'package:classic_ludo/bowling/ui/bowling_mode_select_screen.dart';

void main() {
  group('Ten-Pin Bowling Scoring Tests', () {
    test('Open frame calculates raw sum', () {
      final frames = List.generate(4, (i) => BowlingFrame(frameIndex: i));
      frames[0].roll1 = 3;
      frames[0].roll2 = 4;
      BowlingScoring.recalculateScores(frames);

      expect(frames[0].frameScore, 7);
      expect(frames[0].cumulativeScore, 7);
    });

    test('Spare (7/3) followed by 5 on next roll scores 15 in that frame', () {
      final frames = List.generate(4, (i) => BowlingFrame(frameIndex: i));
      frames[0].roll1 = 7;
      frames[0].roll2 = 3; // Spare!
      frames[1].roll1 = 5;
      frames[1].roll2 = 2; // Open 7
      BowlingScoring.recalculateScores(frames);

      // Frame 0 score = 10 + 5 = 15
      expect(frames[0].frameScore, 15);
      expect(frames[0].cumulativeScore, 15);

      // Frame 1 score = 5 + 2 = 7, cumulative = 15 + 7 = 22
      expect(frames[1].frameScore, 7);
      expect(frames[1].cumulativeScore, 22);
    });

    test('Strike (10) followed by 4 and 3 scores 17 in that frame', () {
      final frames = List.generate(4, (i) => BowlingFrame(frameIndex: i));
      frames[0].roll1 = 10; // Strike!
      frames[1].roll1 = 4;
      frames[1].roll2 = 3; // Open 7
      BowlingScoring.recalculateScores(frames);

      // Frame 0 score = 10 + 4 + 3 = 17
      expect(frames[0].frameScore, 17);
      expect(frames[0].cumulativeScore, 17);

      // Frame 1 score = 7, cumulative = 24
      expect(frames[1].frameScore, 7);
      expect(frames[1].cumulativeScore, 24);
    });

    test('Consecutive strikes (double & turkey) accumulate bonus rolls', () {
      final frames = List.generate(4, (i) => BowlingFrame(frameIndex: i));
      frames[0].roll1 = 10; // Strike
      frames[1].roll1 = 10; // Strike
      frames[2].roll1 = 4;
      frames[2].roll2 = 2; // Open 6
      BowlingScoring.recalculateScores(frames);

      // Frame 0: 10 + 10 + 4 = 24
      expect(frames[0].frameScore, 24);
      expect(frames[0].cumulativeScore, 24);

      // Frame 1: 10 + 4 + 2 = 16, cumulative = 24 + 16 = 40
      expect(frames[1].frameScore, 16);
      expect(frames[1].cumulativeScore, 40);

      // Frame 2: 6, cumulative = 46
      expect(frames[2].frameScore, 6);
      expect(frames[2].cumulativeScore, 46);
    });

    test('Final Frame 4 bonus rolls for strike and spare', () {
      // Case A: Strike in Frame 4 earns 2 extra rolls
      final framesA = List.generate(4, (i) => BowlingFrame(frameIndex: i));
      framesA[0].roll1 = 5;
      framesA[0].roll2 = 3; // 8
      framesA[1].roll1 = 6;
      framesA[1].roll2 = 2; // 8
      framesA[2].roll1 = 7;
      framesA[2].roll2 = 1; // 8
      framesA[3].roll1 = 10; // Strike in 4th!
      framesA[3].roll2 = 10; // Bonus roll 2
      framesA[3].roll3 = 10; // Bonus roll 3
      BowlingScoring.recalculateScores(framesA);

      expect(framesA[3].frameScore, 30);
      expect(framesA[3].cumulativeScore, 8 + 8 + 8 + 30);

      // Case B: Spare in Frame 4 earns 1 extra roll
      final framesB = List.generate(4, (i) => BowlingFrame(frameIndex: i));
      framesB[3].roll1 = 7;
      framesB[3].roll2 = 3; // Spare
      framesB[3].roll3 = 9; // Bonus roll
      BowlingScoring.recalculateScores(framesB);

      expect(framesB[3].frameScore, 19);
    });

    test('Perfect game of 4 frames scores exactly 120 points', () {
      final frames = List.generate(4, (i) => BowlingFrame(frameIndex: i));
      frames[0].roll1 = 10;
      frames[1].roll1 = 10;
      frames[2].roll1 = 10;
      frames[3].roll1 = 10;
      frames[3].roll2 = 10;
      frames[3].roll3 = 10;
      BowlingScoring.recalculateScores(frames);

      // Frame 0: 10 + 10 + 10 = 30
      expect(frames[0].frameScore, 30);
      expect(frames[0].cumulativeScore, 30);

      // Frame 1: 10 + 10 + 10 = 30
      expect(frames[1].frameScore, 30);
      expect(frames[1].cumulativeScore, 60);

      // Frame 2: 10 + 10 + 10 = 30
      expect(frames[2].frameScore, 30);
      expect(frames[2].cumulativeScore, 90);

      // Frame 3: 10 + 10 + 10 = 30
      expect(frames[3].frameScore, 30);
      expect(frames[3].cumulativeScore, 120);

      expect(BowlingConfig.perfectGameScore, 120);
    });

    test('Score symbols format correctly (X, /, -, numbers)', () {
      expect(BowlingScoring.formatRollSymbol(10, isFirstRoll: true), 'X');
      expect(BowlingScoring.formatRollSymbol(0, isFirstRoll: true), '-');
      expect(BowlingScoring.formatRollSymbol(7, isFirstRoll: true), '7');
      expect(
        BowlingScoring.formatRollSymbol(3, previousRoll: 7, isFirstRoll: false),
        '/',
      );
      expect(
        BowlingScoring.formatRollSymbol(0, previousRoll: 5, isFirstRoll: false),
        '-',
      );
      expect(
        BowlingScoring.formatRollSymbol(10, previousRoll: 10, isFirstRoll: false),
        'X',
      );
    });
  });

  group('Turn Order & Pin Reset Logic Tests', () {
    test('Strike on roll 1 completes frame in frames 1-3', () {
      final frame = BowlingFrame(frameIndex: 0, roll1: 10);
      expect(frame.isStrike, isTrue);
      expect(frame.isCompleted, isTrue);
    });

    test('Non-strike on roll 1 leaves frame incomplete until roll 2', () {
      final frame = BowlingFrame(frameIndex: 0, roll1: 7);
      expect(frame.isStrike, isFalse);
      expect(frame.isCompleted, isFalse);

      frame.roll2 = 2;
      expect(frame.isCompleted, isTrue);
    });

    test('Frame 4 completion requires bonus rolls on strike or spare', () {
      final frame = BowlingFrame(frameIndex: 3, roll1: 10);
      expect(frame.isCompleted, isFalse);

      frame.roll2 = 10;
      expect(frame.isCompleted, isFalse);

      frame.roll3 = 10;
      expect(frame.isCompleted, isTrue);
    });

    test('Pin clearing removes knocked pins and leaves standing pins in place', () {
      final pins = PinRackGenerator.createInitialRack();
      expect(BowlingPhysics.countStandingPins(pins), 10);

      // Knock pin 1 and pin 2
      pins[0].isKnocked = true;
      pins[1].tiltAngle = 1.2;

      BowlingPhysics.clearKnockedPins(pins);

      expect(pins[0].isCleared, isTrue);
      expect(pins[1].isCleared, isTrue);
      expect(pins[2].isCleared, isFalse);
      expect(BowlingPhysics.countStandingPins(pins), 8);
    });
  });

  group('Physics & Collision Tests', () {
    test('Clean center hit knocks all 10 pins (strike simulation)', () {
      final pins = PinRackGenerator.createInitialRack();
      final ball = BowlingBall(
        position: const Vector3(0.0, 1700.0, 0.0),
        velocity: const Vector3(0.0, 1400.0, 0.0),
        isRolling: true,
      );

      // Step physics until settled
      for (int i = 0; i < 180; i++) {
        BowlingPhysics.step(ball, pins, 0.016);
      }

      final standing = BowlingPhysics.countStandingPins(pins);
      expect(standing, 0); // All ten pins cleanly knocked down in center smash
    });

    test('Gutter ball drops into gutter and knocks zero pins', () {
      final pins = PinRackGenerator.createInitialRack();
      // Launch ball severely angled off lane
      final ball = BowlingBall(
        position: const Vector3(0.0, 200.0, 0.0),
        velocity: const Vector3(400.0, 900.0, 0.0), // Hard right
        isRolling: true,
      );

      for (int i = 0; i < 200; i++) {
        BowlingPhysics.step(ball, pins, 0.016);
      }

      expect(ball.inGutter, isTrue);
      // Gutter ball bypasses pins entirely
      final standing = BowlingPhysics.countStandingPins(pins);
      expect(standing, 10);
    });

    test('Poor glancing hit leaves multiple pins standing', () {
      final pins = PinRackGenerator.createInitialRack();
      // Clip only the rightmost pin 10
      final ball = BowlingBall(
        position: Vector3(pins[9].initialPosition.x + 8.0, 1800.0, 0.0),
        velocity: const Vector3(0.0, 900.0, 0.0),
        isRolling: true,
      );

      for (int i = 0; i < 150; i++) {
        BowlingPhysics.step(ball, pins, 0.016);
      }

      final standing = BowlingPhysics.countStandingPins(pins);
      expect(standing, greaterThan(4)); // Leaves headpin and left cluster standing
    });

    test('Pin standing check enforces tilt and displacement limits', () {
      final pin = BowlingPin(
        pinNumber: 1,
        initialPosition: const Vector3(0, 1800, 0),
      );

      expect(BowlingPhysics.isPinStanding(pin), isTrue);

      pin.tiltAngle = 0.6; // Past knock threshold
      expect(BowlingPhysics.isPinStanding(pin), isFalse);

      pin.tiltAngle = 0.0;
      pin.position = const Vector3(25, 1800, 0); // Displaced past threshold
      expect(BowlingPhysics.isPinStanding(pin), isFalse);
    });
  });

  group('Bowling AI Tests', () {
    test('AI pocket plan generates valid speed and aim angles', () {
      final ai = BowlingAI();
      final pins = PinRackGenerator.createInitialRack();
      final plan = ai.planRoll(currentPins: pins, isFreshRack: true);

      expect(plan.rollSpeed, greaterThanOrEqualTo(BowlingConfig.minRollSpeed));
      expect(plan.rollSpeed, lessThanOrEqualTo(BowlingConfig.maxRollSpeed));
      expect(plan.aimAngle.abs(), lessThan(BowlingConfig.maxAimAngleRadians));
    });

    test('AI spare plan targets standing pins centroid', () {
      final ai = BowlingAI();
      final pins = PinRackGenerator.createInitialRack();
      // Leave only pin 7 (far left)
      for (int i = 0; i < pins.length; i++) {
        if (pins[i].pinNumber != 7) {
          pins[i].isCleared = true;
        }
      }

      final plan = ai.planRoll(currentPins: pins, isFreshRack: false);
      // Pin 7 is to the left, so aim angle should be negative (leftward)
      expect(plan.aimAngle, lessThan(0.0));
    });
  });

  group('Headless Full Match Simulation', () {
    test('Two AI players complete full 4-frame match with valid scores', () {
      final p1 = BowlingPlayer(id: 'p1', name: 'Player 1', isComputer: true);
      final p2 = BowlingPlayer(id: 'p2', name: 'Computer', isComputer: true);
      final ai = BowlingAI();

      for (int f = 0; f < BowlingConfig.totalFrames; f++) {
        for (final p in [p1, p2]) {
          var pins = PinRackGenerator.createInitialRack();
          // Roll 1
          final plan1 = ai.planRoll(currentPins: pins, isFreshRack: true);
          final ball1 = BowlingBall(
            position: Vector3(plan1.startX, BowlingConfig.ballStartZ, 0.0),
            velocity: Vector3(
              plan1.rollSpeed * 0.02,
              plan1.rollSpeed,
              0.0,
            ),
            isRolling: true,
          );
          for (int step = 0; step < 160; step++) {
            BowlingPhysics.step(ball1, pins, 0.016);
          }
          final standingAfterR1 = BowlingPhysics.countStandingPins(pins);
          final r1Knocked = (10 - standingAfterR1).clamp(0, 10);
          p.frames[f].roll1 = r1Knocked;

          // Check roll 2 or roll 3
          if (f < 3) {
            if (r1Knocked < 10) {
              BowlingPhysics.clearKnockedPins(pins);
              final plan2 = ai.planRoll(currentPins: pins, isFreshRack: false);
              final ball2 = BowlingBall(
                position: Vector3(plan2.startX, BowlingConfig.ballStartZ, 0.0),
                velocity: Vector3(plan2.rollSpeed * 0.02, plan2.rollSpeed, 0.0),
                isRolling: true,
              );
              for (int step = 0; step < 160; step++) {
                BowlingPhysics.step(ball2, pins, 0.016);
              }
              final standingAfterR2 = BowlingPhysics.countStandingPins(pins);
              p.frames[f].roll2 = (standingAfterR1 - standingAfterR2).clamp(0, standingAfterR1);
            }
          } else {
            // Frame 4
            p.frames[f].roll2 = 7;
            if (p.frames[f].roll1 == 10 || (p.frames[f].roll1! + p.frames[f].roll2! == 10)) {
              p.frames[f].roll3 = 8;
            }
          }
        }
      }

      BowlingScoring.recalculateScores(p1.frames);
      BowlingScoring.recalculateScores(p2.frames);

      expect(p1.totalScore, greaterThan(0));
      expect(p2.totalScore, greaterThan(0));
      expect(p1.totalScore, lessThanOrEqualTo(120));
      expect(p2.totalScore, lessThanOrEqualTo(120));
    });
  });

  group('Catalog & Registration Tests', () {
    test('Bowling is properly registered in GameCatalog', () {
      final bowling = GameCatalog.all.firstWhere((g) => g.id == 'bowling');
      expect(bowling.title, 'Ten-Pin Bowling');
      expect(bowling.hasComputerMode, isTrue);
      expect(bowling.minPlayers, 2);
      expect(bowling.maxPlayers, 2);
      expect(bowling.launch(), isA<BowlingModeSelectScreen>());
    });
  });

  group('Widget & Visual Screenshot Tests', () {
    final viewports = [
      const Size(360, 640),
      const Size(390, 844),
      const Size(412, 923),
    ];

    for (final vp in viewports) {
      final suffix = '${vp.width.toInt()}x${vp.height.toInt()}';

      testWidgets('Bowling visual states and screenshots on $suffix', (tester) async {
        tester.view.physicalSize = Size(vp.width, vp.height);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1. Start Screen with Full Rack
        final startKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: startKey,
              child: const BowlingGameScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('10 Pins Standing'), findsOneWidget);
        expect(find.text('FRAME 1/4 · ROLL 1'), findsOneWidget);

        await tester.runAsync(() async {
          final boundary = startKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 2.0);
            final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              Directory('test/screenshots').createSync(recursive: true);
              File('test/screenshots/bowling_start_$suffix.png')
                  .writeAsBytesSync(byteData.buffer.asUint8List());
              if (vp.width == 390) {
                File('test/screenshots/bowling_start.png')
                    .writeAsBytesSync(byteData.buffer.asUint8List());
              }
            }
          }
        });

        // 2. Aiming State with Aim Guide
        final aimKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: aimKey,
              child: const BowlingGameScreen(
                initialIsAiming: true,
                initialAimAngle: 0.08,
                initialSpinHook: -0.25,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.runAsync(() async {
          final boundary = aimKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 2.0);
            final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              File('test/screenshots/bowling_aim_$suffix.png')
                  .writeAsBytesSync(byteData.buffer.asUint8List());
              if (vp.width == 390) {
                File('test/screenshots/bowling_aim.png')
                    .writeAsBytesSync(byteData.buffer.asUint8List());
              }
            }
          }
        });

        // 3. Mid-Roll / Pin Impact State
        final rollPins = PinRackGenerator.createInitialRack();
        rollPins[0].position = const Vector3(-8.0, 1815.0, 0);
        rollPins[0].isKnocked = true;
        rollPins[0].tiltAngle = 0.9;
        rollPins[1].position = const Vector3(-20.0, 1835.0, 0);
        rollPins[1].isKnocked = true;
        rollPins[1].tiltAngle = 0.6;
        rollPins[2].position = const Vector3(18.0, 1830.0, 0);
        rollPins[2].isKnocked = true;
        rollPins[2].tiltAngle = 0.7;

        final rollBall = BowlingBall(
          position: const Vector3(1.5, 1780.0, 0.0),
          velocity: const Vector3(8.0, 950.0, 0.0),
          isRolling: true,
        );

        final rollKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: rollKey,
              child: BowlingGameScreen(
                initialPins: rollPins,
                initialBall: rollBall,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 60));

        await tester.runAsync(() async {
          final boundary = rollKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 2.0);
            final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              File('test/screenshots/bowling_roll_$suffix.png')
                  .writeAsBytesSync(byteData.buffer.asUint8List());
              if (vp.width == 390) {
                File('test/screenshots/bowling_roll.png')
                    .writeAsBytesSync(byteData.buffer.asUint8List());
              }
            }
          }
        });

        // 4. Strike Celebration State with Scoreboard
        final strikePins = PinRackGenerator.createInitialRack();
        const scatterOffsets = [
          Vector3(-12.0, 1850.0, 0),
          Vector3(-24.0, 1860.0, 0),
          Vector3(18.0, 1865.0, 0),
          Vector3(-38.0, 1890.0, 0),
          Vector3(0.0, 1920.0, 0),
          Vector3(36.0, 1890.0, 0),
          Vector3(-48.0, 1930.0, 0),
          Vector3(-16.0, 1940.0, 0),
          Vector3(14.0, 1945.0, 0),
          Vector3(46.0, 1935.0, 0),
        ];
        for (int i = 0; i < strikePins.length; i++) {
          strikePins[i].position = scatterOffsets[i];
          strikePins[i].isKnocked = true;
          strikePins[i].tiltAngle = 1.35;
        }

        final strikePlayers = [
          BowlingPlayer(
            id: 'p1',
            name: 'Player 1',
            frames: [
              BowlingFrame(frameIndex: 0, roll1: 10, cumulativeScore: 30),
              BowlingFrame(frameIndex: 1, roll1: 10, cumulativeScore: 60),
              BowlingFrame(frameIndex: 2, roll1: 10),
              BowlingFrame(frameIndex: 3),
            ],
          ),
          BowlingPlayer(
            id: 'p2',
            name: 'Player 2',
            frames: [
              BowlingFrame(frameIndex: 0, roll1: 7, roll2: 3, cumulativeScore: 15),
              BowlingFrame(frameIndex: 1, roll1: 5, roll2: 2, cumulativeScore: 22),
              BowlingFrame(frameIndex: 2),
              BowlingFrame(frameIndex: 3),
            ],
          ),
        ];

        final strikeKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: strikeKey,
              child: BowlingGameScreen(
                initialPlayers: strikePlayers,
                initialPins: strikePins,
                initialStatusBanner: 'STRIKE! 🎳',
                initialFrameIndex: 2,
                initialRollInFrame: 1,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('STRIKE! 🎳'), findsOneWidget);

        await tester.runAsync(() async {
          final boundary = strikeKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 2.0);
            final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              File('test/screenshots/bowling_strike_$suffix.png')
                  .writeAsBytesSync(byteData.buffer.asUint8List());
              if (vp.width == 390) {
                File('test/screenshots/bowling_strike.png')
                    .writeAsBytesSync(byteData.buffer.asUint8List());
              }
            }
          }
        });
      });
    }

    testWidgets('Mode select screen renders options and rules dialog', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: BowlingModeSelectScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ten-Pin Bowling'), findsOneWidget);
      expect(find.text('Play with Friend'), findsOneWidget);
      expect(find.text('Play Computer'), findsOneWidget);

      // Open rules dialog
      await tester.tap(find.byIcon(Icons.help_outline_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Ten-Pin Bowling Rules'), findsOneWidget);
      expect(find.text('Strike (X)'), findsOneWidget);
      expect(find.text('Spare (/)'), findsOneWidget);

      await tester.tap(find.text('Got It!'));
      await tester.pumpAndSettle();
      expect(find.text('Ten-Pin Bowling Rules'), findsNothing);
    });
  });
}
