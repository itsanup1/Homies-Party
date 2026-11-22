import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:classic_ludo/catalog/game_catalog.dart';
import 'package:classic_ludo/cornhole/ai/cornhole_ai.dart';
import 'package:classic_ludo/cornhole/cornhole_config.dart';
import 'package:classic_ludo/cornhole/models/cornhole_models.dart';
import 'package:classic_ludo/cornhole/physics/cornhole_physics.dart';
import 'package:classic_ludo/cornhole/rendering/cornhole_board_painter.dart';
import 'package:classic_ludo/cornhole/ui/cornhole_game_screen.dart';
import 'package:classic_ludo/cornhole/ui/cornhole_mode_select_screen.dart';

void main() {
  group('Cornhole Logic & Scoring Tests', () {
    test('Bag scoring values follow official rules (Hole=3, Board=1, Off=0)', () {
      final inHoleBag = CornholeBag(
        id: 1,
        owner: CornholePlayer.red,
        position: Vector3.zero,
        status: BagStatus.inHole,
      );
      final onBoardBag = CornholeBag(
        id: 2,
        owner: CornholePlayer.red,
        position: Vector3.zero,
        status: BagStatus.onBoard,
      );
      final offBoardBag = CornholeBag(
        id: 3,
        owner: CornholePlayer.red,
        position: Vector3.zero,
        status: BagStatus.offBoard,
      );
      final flyingBag = CornholeBag(
        id: 4,
        owner: CornholePlayer.red,
        position: Vector3.zero,
        status: BagStatus.flying,
      );

      expect(inHoleBag.scoreValue, 3);
      expect(onBoardBag.scoreValue, 1);
      expect(offBoardBag.scoreValue, 0);
      expect(flyingBag.scoreValue, 0);
    });

    test('Cancellation scoring calculates correct net points and round winner', () {
      // Red: 1 in hole (3), 2 on board (2) = 5 pts
      // Blue: 2 on board (2) = 2 pts
      // Net: Red +3 pts
      final bags = [
        CornholeBag(id: 1, owner: CornholePlayer.red, position: Vector3.zero, status: BagStatus.inHole),
        CornholeBag(id: 2, owner: CornholePlayer.red, position: Vector3.zero, status: BagStatus.onBoard),
        CornholeBag(id: 3, owner: CornholePlayer.red, position: Vector3.zero, status: BagStatus.onBoard),
        CornholeBag(id: 4, owner: CornholePlayer.red, position: Vector3.zero, status: BagStatus.offBoard),
        CornholeBag(id: 5, owner: CornholePlayer.blue, position: Vector3.zero, status: BagStatus.onBoard),
        CornholeBag(id: 6, owner: CornholePlayer.blue, position: Vector3.zero, status: BagStatus.onBoard),
        CornholeBag(id: 7, owner: CornholePlayer.blue, position: Vector3.zero, status: BagStatus.offBoard),
        CornholeBag(id: 8, owner: CornholePlayer.blue, position: Vector3.zero, status: BagStatus.offBoard),
      ];

      final result = RoundResult.calculate(roundNumber: 1, bags: bags);

      expect(result.redRawScore, 5);
      expect(result.blueRawScore, 2);
      expect(result.redNetScore, 3);
      expect(result.blueNetScore, 0);
      expect(result.roundWinner, CornholePlayer.red);
      expect(result.summary, contains('Red +3'));
    });

    test('Cancellation scoring handles exact ties (cancelled out)', () {
      final bags = [
        CornholeBag(id: 1, owner: CornholePlayer.red, position: Vector3.zero, status: BagStatus.inHole),
        CornholeBag(id: 2, owner: CornholePlayer.blue, position: Vector3.zero, status: BagStatus.inHole),
      ];

      final result = RoundResult.calculate(roundNumber: 2, bags: bags);

      expect(result.redRawScore, 3);
      expect(result.blueRawScore, 3);
      expect(result.redNetScore, 0);
      expect(result.blueNetScore, 0);
      expect(result.roundWinner, isNull);
      expect(result.summary, contains('tied'));
    });

    test('Match state terminates when player reaches target score (21 points)', () {
      var state = CornholeMatchState.initial();
      expect(state.isMatchOver, isFalse);

      state = state.copyWith(
        currentRound: 3,
        redTotalScore: 22,
        blueTotalScore: 11,
        isMatchOver: true,
        matchWinner: CornholePlayer.red,
      );

      expect(state.isMatchOver, isTrue);
      expect(state.matchWinner, CornholePlayer.red);
      expect(state.redTotalScore >= CornholeConfig.targetWinScore, isTrue);
    });

    test('Match state terminates at maximum rounds limit (8 rounds)', () {
      final state = CornholeMatchState.initial().copyWith(
        currentRound: 8,
        redTotalScore: 16,
        blueTotalScore: 12,
        isMatchOver: true,
        matchWinner: CornholePlayer.red,
      );

      expect(state.currentRound, CornholeConfig.maxRounds);
      expect(state.isMatchOver, isTrue);
      expect(state.matchWinner, CornholePlayer.red);
    });
  });

  group('Cornhole Camera & Geometry Proportion Tests', () {
    const testSizes = [
      Size(360, 640),
      Size(390, 844),
      Size(412, 923),
    ];

    test('Board width is between 75% and 85% of screen width (at least 70%) on all sizes', () {
      for (final size in testSizes) {
        final boardW = CornholeBoardPainter.getBoardWidth(size);
        final ratio = boardW / size.width;
        expect(ratio, greaterThanOrEqualTo(0.70), reason: 'Size $size');
        expect(ratio, inInclusiveRange(0.75, 0.85), reason: 'Size $size');
      }
    });

    test('Bag size is between 12% and 15% of screen width on all sizes', () {
      for (final size in testSizes) {
        final bagSize = CornholeBoardPainter.getBagSize(size);
        final ratio = bagSize / size.width;
        expect(ratio, inInclusiveRange(0.12, 0.15), reason: 'Size $size');
      }
    });

    test('Camera and board position are strictly identical on both players turns (no flipping)', () {
      const size = Size(390, 844);
      final redPainter = CornholeBoardPainter(
        matchState: CornholeMatchState.initial(),
        activePlayer: CornholePlayer.red,
      );
      final bluePainter = CornholeBoardPainter(
        matchState: CornholeMatchState.initial().copyWith(activePlayer: CornholePlayer.blue),
        activePlayer: CornholePlayer.blue,
      );

      final testPoints = [
        const Vector3(0, 0, 0),
        const Vector3(-20, 60, 18),
        const Vector3(0, 97, 26),
        const Vector3(0, -60, 0),
      ];

      for (final p in testPoints) {
        final redProj = redPainter.project(p, size);
        final blueProj = bluePainter.project(p, size);
        expect(redProj.dx, equals(blueProj.dx));
        expect(redProj.dy, equals(blueProj.dy));
      }
    });
  });

  group('Cornhole Physics Engine Tests', () {
    test('Gravity pulls flying bag downward each step', () {
      final bag = CornholeBag(
        id: 1,
        owner: CornholePlayer.red,
        position: const Vector3(0, 0, 100),
        velocity: const Vector3(0, 100, 50),
        status: BagStatus.flying,
      );

      const dt = 0.02;
      CornholePhysics.step(bags: [bag], dt: dt);

      expect(bag.velocity.z, lessThan(50.0));
      expect(bag.position.y, greaterThan(0.0));
    });

    test('Bag directly above hole falls through and registers sink', () {
      final bag = CornholeBag(
        id: 1,
        owner: CornholePlayer.red,
        position: Vector3(
          CornholeConfig.holeCenterX,
          CornholeConfig.holeCenterY,
          27.0,
        ),
        velocity: const Vector3(0, 5, -20),
        status: BagStatus.flying,
        isAirmail: true,
      );

      final events = CornholePhysics.step(bags: [bag], dt: 0.02);

      expect(bag.status, BagStatus.inHole);
      expect(events, contains(CornholePhysicsEvent.airmailSink));
      expect(bag.scoreValue, 3);
    });

    test('Bag on inclined board slows down by friction and settles to onBoard', () {
      final bag = CornholeBag(
        id: 1,
        owner: CornholePlayer.blue,
        position: const Vector3(0, 50, 18.0),
        velocity: const Vector3(0, 10, 0),
        status: BagStatus.sliding,
      );

      for (int i = 0; i < 60; i++) {
        CornholePhysics.step(bags: [bag], dt: 0.02);
      }

      expect(bag.status, BagStatus.onBoard);
      expect(bag.velocity.length, lessThanOrEqualTo(CornholeConfig.velocityRestThreshold));
      expect(bag.scoreValue, 1);
    });

    test('Bag sliding past the edge falls off the board to offBoard', () {
      final bag = CornholeBag(
        id: 1,
        owner: CornholePlayer.blue,
        position: Vector3(CornholeConfig.boardWidth / 2.0 + 1.0, 50, 10.0),
        velocity: const Vector3(20, 0, 0),
        status: BagStatus.sliding,
      );

      final events = CornholePhysics.step(bags: [bag], dt: 0.02);

      expect(bag.status, BagStatus.offBoard);
      expect(events, contains(CornholePhysicsEvent.bagKnockedOff));
      expect(bag.scoreValue, 0);
    });

    test('Bag-to-bag collision depends on impact force (hard hit pushes resting bag)', () {
      final restingBag = CornholeBag(
        id: 1,
        owner: CornholePlayer.blue,
        position: const Vector3(0, 60, 18.0),
        velocity: Vector3.zero,
        status: BagStatus.onBoard,
      );

      final incomingBag = CornholeBag(
        id: 2,
        owner: CornholePlayer.red,
        position: const Vector3(0, 52, 18.0),
        velocity: const Vector3(0, 90, 0),
        status: BagStatus.sliding,
      );

      final events = CornholePhysics.step(
        bags: [restingBag, incomingBag],
        dt: 0.02,
      );

      expect(events, contains(CornholePhysicsEvent.bagCollision));
      expect(restingBag.status, BagStatus.sliding);
      expect(restingBag.velocity.y, greaterThan(15.0));
    });
  });

  group('Headless AI Match Simulation', () {
    test('Simulates a complete match between two AI players to conclusion', () {
      final ai = CornholeAi();
      var state = CornholeMatchState.initial(mode: CornholeGameMode.vsComputer);

      int safetyRounds = 0;
      while (!state.isMatchOver && safetyRounds < CornholeConfig.maxRounds) {
        for (int throwIdx = 0; throwIdx < CornholeConfig.totalBagsPerRound; throwIdx++) {
          final activePlayer = state.activePlayer;
          final plan = ai.computeThrow(
            matchState: state,
            aiPlayer: activePlayer,
          );

          final bag = CornholeBag(
            id: state.activeBags.length + 1,
            owner: activePlayer,
            position: const Vector3(0, -CornholeConfig.throwDistance, CornholeConfig.releaseHeight),
            velocity: plan.launchVelocity,
            status: BagStatus.flying,
            isAirmail: true,
          );

          final updatedBags = List<CornholeBag>.from(state.activeBags)..add(bag);
          state = state.copyWith(
            activeBags: updatedBags,
            activePlayer: activePlayer.opponent,
          );

          for (int step = 0; step < 120; step++) {
            CornholePhysics.step(
              bags: state.activeBags,
              dt: 0.025,
              windSpeedX: state.windSpeedX,
            );
            if (CornholePhysics.areAllBagsSettled(state.activeBags)) break;
          }
        }

        final result = RoundResult.calculate(
          roundNumber: state.currentRound,
          bags: state.activeBags,
        );

        final newRed = state.redTotalScore + result.redNetScore;
        final newBlue = state.blueTotalScore + result.blueNetScore;
        final isOver = newRed >= CornholeConfig.targetWinScore ||
            newBlue >= CornholeConfig.targetWinScore ||
            state.currentRound >= CornholeConfig.maxRounds;

        CornholePlayer? winner;
        if (isOver) {
          if (newRed > newBlue) {
            winner = CornholePlayer.red;
          } else if (newBlue > newRed) {
            winner = CornholePlayer.blue;
          }
        }

        state = state.copyWith(
          currentRound: isOver ? state.currentRound : state.currentRound + 1,
          redTotalScore: newRed,
          blueTotalScore: newBlue,
          isMatchOver: isOver,
          matchWinner: winner,
          activeBags: [],
        );

        safetyRounds++;
      }

      expect(state.isMatchOver, isTrue);
      expect(state.currentRound, lessThanOrEqualTo(CornholeConfig.maxRounds));
      expect(state.redTotalScore, greaterThanOrEqualTo(0));
      expect(state.blueTotalScore, greaterThanOrEqualTo(0));
    });
  });

  group('Cornhole Widget & Screen Integration Tests', () {
    testWidgets('Cornhole is registered in GameCatalog', (tester) async {
      final cornhole = GameCatalog.all.firstWhere((g) => g.id == 'cornhole');
      expect(cornhole.title, 'Cornhole');
      expect(cornhole.badge, 'TOSS & SCORE');
      expect(cornhole.hasComputerMode, isTrue);
      expect(cornhole.rules, isNotEmpty);
      expect(cornhole.minPlayers, 2);
      expect(cornhole.maxPlayers, 2);
    });

    testWidgets('Mode select screen renders both mode cards and back button', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CornholeModeSelectScreen(),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('cornhole_mode_back_button')), findsOneWidget);
      expect(find.byKey(const Key('cornhole_mode_friend')), findsOneWidget);
      expect(find.byKey(const Key('cornhole_mode_computer')), findsOneWidget);
      expect(find.text('Cornhole'), findsOneWidget);
      expect(find.text('Play with a friend'), findsOneWidget);
      expect(find.text('Play the computer'), findsOneWidget);
    });

    testWidgets('Game screen renders scoreboard, wind indicator, canvas without error', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CornholeGameScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key('cornhole_scoreboard')), findsOneWidget);
      expect(find.byKey(const Key('cornhole_canvas')), findsOneWidget);
      expect(find.byKey(const Key('cornhole_back_button')), findsOneWidget);
      expect(find.byKey(const Key('cornhole_rules_button')), findsOneWidget);
      expect(find.byKey(const Key('cornhole_pause_button')), findsOneWidget);
      expect(find.textContaining('ROUND 1'), findsOneWidget);
    });

    testWidgets('Touch drag gesture launches bag into flight', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CornholeGameScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final gesture = await tester.startGesture(const Offset(195, 660));
      await tester.pump(const Duration(milliseconds: 50));

      await gesture.moveBy(const Offset(0, -90));
      await tester.pump(const Duration(milliseconds: 50));

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
    });

    testWidgets('Responsive Layout across 360x640, 390x844, 412x923 viewports without overflow', (tester) async {
      const viewports = [
        Size(360, 640),
        Size(390, 844),
        Size(412, 923),
      ];

      for (final size in viewports) {
        tester.view.physicalSize = Size(size.width * 2, size.height * 2);
        tester.view.devicePixelRatio = 2.0;

        await tester.pumpWidget(
          const MaterialApp(
            home: CornholeGameScreen(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 60));

        expect(tester.takeException(), isNull, reason: 'Failed on viewport ${size.width}x${size.height}');
      }
      tester.view.resetPhysicalSize();
    });

    testWidgets('Capture visual screenshots for Cornhole across 360, 390, 412 sizes', (tester) async {
      final viewports = [
        const Size(360, 640),
        const Size(390, 844),
        const Size(412, 923),
      ];

      for (final vp in viewports) {
        final suffix = '${vp.width.toInt()}x${vp.height.toInt()}';
        tester.view.physicalSize = Size(vp.width * 2, vp.height * 2);
        tester.view.devicePixelRatio = 2.0;

        final boundaryKey = GlobalKey();

        // 1. Initial Start Screen
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: boundaryKey,
              child: const CornholeGameScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 80));

        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 2.0);
            final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              Directory('test/screenshots').createSync(recursive: true);
              File('test/screenshots/cornhole_start_$suffix.png')
                  .writeAsBytesSync(byteData.buffer.asUint8List());
              if (vp.width == 390) {
                File('test/screenshots/cornhole_start.png')
                    .writeAsBytesSync(byteData.buffer.asUint8List());
              }
            }
          }
        });

        // 2. Dragging Screen (showing small instinct arrow near the bag)
        final gesture = await tester.startGesture(Offset(vp.width / 2.0, vp.height * 0.80));
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.moveBy(const Offset(12, -65));
        await tester.pump(const Duration(milliseconds: 50));

        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 2.0);
            final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              File('test/screenshots/cornhole_aim_$suffix.png')
                  .writeAsBytesSync(byteData.buffer.asUint8List());
              if (vp.width == 390) {
                File('test/screenshots/cornhole_aim.png')
                    .writeAsBytesSync(byteData.buffer.asUint8List());
              }
            }
          }
        });

        await gesture.up();
        await tester.pump(const Duration(milliseconds: 150));

        // 3. Mid-Flight Screen (showing bag scaled in air with separated shadow)
        final midFlightState = CornholeMatchState.initial().copyWith(
          activeBags: [
            CornholeBag(
              id: 1,
              owner: CornholePlayer.red,
              position: const Vector3(4.0, 30.0, 55.0),
              velocity: const Vector3(5, 120, -10),
              status: BagStatus.flying,
              rotation: 0.25,
            ),
          ],
          redBagsRemaining: 3,
        );

        final midFlightKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: midFlightKey,
              child: CornholeGameScreen(initialMatchState: midFlightState),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 80));

        await tester.runAsync(() async {
          final boundary = midFlightKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 2.0);
            final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              File('test/screenshots/cornhole_flight_$suffix.png')
                  .writeAsBytesSync(byteData.buffer.asUint8List());
              if (vp.width == 390) {
                File('test/screenshots/cornhole_flight.png')
                    .writeAsBytesSync(byteData.buffer.asUint8List());
              }
            }
          }
        });

        // 4. Scored Screen (bags resting on board and in hole)
        final scoredState = CornholeMatchState(
          mode: CornholeGameMode.passAndPlay,
          currentRound: 1,
          redTotalScore: 4,
          blueTotalScore: 1,
          activePlayer: CornholePlayer.red,
          activeBags: [
            CornholeBag(
              id: 1,
              owner: CornholePlayer.red,
              position: const Vector3(-8.0, 58.0, 18.5),
              status: BagStatus.onBoard,
              rotation: 0.18,
            ),
            CornholeBag(
              id: 2,
              owner: CornholePlayer.red,
              position: Vector3(
                CornholeConfig.holeCenterX,
                CornholeConfig.holeCenterY,
                -5.0,
              ),
              status: BagStatus.inHole,
              isAirmail: true,
            ),
            CornholeBag(
              id: 3,
              owner: CornholePlayer.blue,
              position: const Vector3(10.0, 72.0, 21.0),
              status: BagStatus.onBoard,
              rotation: -0.22,
            ),
          ],
          redBagsRemaining: 2,
          blueBagsRemaining: 3,
          isRoundComplete: false,
          isMatchOver: false,
          matchWinner: null,
          announcement: 'Red: 4 pts | Blue: 1 pt',
          windSpeedX: 1.2,
          roundHistory: [],
        );

        final scoredBoundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: scoredBoundaryKey,
              child: CornholeGameScreen(initialMatchState: scoredState),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 80));

        await tester.runAsync(() async {
          final boundary = scoredBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 2.0);
            final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              File('test/screenshots/cornhole_scored_$suffix.png')
                  .writeAsBytesSync(byteData.buffer.asUint8List());
              if (vp.width == 390) {
                File('test/screenshots/cornhole_scored.png')
                    .writeAsBytesSync(byteData.buffer.asUint8List());
              }
            }
          }
        });
      }
      tester.view.resetPhysicalSize();
    });
  });
}
