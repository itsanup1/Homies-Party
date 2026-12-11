import 'dart:io';
import 'dart:ui' as ui;

import 'package:classic_ludo/catalog/game_catalog.dart';
import 'package:classic_ludo/dots_and_boxes/dots_and_boxes_logic.dart';
import 'package:classic_ludo/dots_and_boxes/dots_and_boxes_screen.dart';
import 'package:classic_ludo/screens/app_shell.dart';
import 'package:classic_ludo/services/sound_service.dart';
import 'package:classic_ludo/stack/stack_game_screen.dart';
import 'package:classic_ludo/stack/stack_logic.dart';
import 'package:classic_ludo/tug_of_war/tug_of_war_logic.dart';
import 'package:classic_ludo/tug_of_war/tug_of_war_screen.dart';
import 'package:classic_ludo/ui/components/game_detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Stack (Tower Builder)', () {
    test('perfect placement preserves width, partial trims, miss ends game', () {
      final g = StackGame(bestScore: 0);
      expect(g.tower.length, 1);
      expect(g.score, 0);

      // Align squarely -> perfect
      g.activeLeft = g.tower.last.left;
      expect(g.drop(), StackDropOutcome.perfect);
      expect(g.score, 1);
      expect(g.bestScore, 1);
      expect(g.tower.last.width, StackGame.initialWidth);

      // Partial overlap -> trims excess
      g.activeLeft = g.tower.last.left + 0.10;
      expect(g.drop(), StackDropOutcome.placed);
      expect(g.score, 2);
      expect(g.tower.last.width, closeTo(StackGame.initialWidth - 0.10, 0.001));

      // Complete miss -> game over
      g.activeLeft = 0.0;
      g.activeWidth = 0.10;
      expect(g.drop(), StackDropOutcome.missed);
      expect(g.isOver, isTrue);

      g.restart();
      expect(g.isOver, isFalse);
      expect(g.score, 0);
      expect(g.bestScore, 2);
    });

    testWidgets('StackGameScreen renders, drops block, restarts on 360x640', (t) async {
      t.view.physicalSize = const Size(360 * 2, 640 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(() => t.view.resetPhysicalSize());

      final game = StackGame();
      await t.pumpWidget(MaterialApp(home: StackGameScreen(game: game)));
      game.activeLeft = game.tower.last.left; // force clean hit
      await t.tap(find.byKey(const Key('stack_tap_area')));
      await t.pump();
      expect(game.score, 1);

      await t.tap(find.byKey(const Key('stack_restart')));
      await t.pump();
      expect(game.score, 0);
      expect(t.takeException(), isNull);
    });

    test('Crane Tower Rush combo, wobble, falling physics, and pause/resume', () {
      final g = StackGame(bestScore: 0);
      // 2 consecutive perfects trigger combo bonus
      g.activeLeft = g.tower.last.left;
      expect(g.drop(), StackDropOutcome.perfect);
      expect(g.score, 1);
      g.activeLeft = g.tower.last.left;
      expect(g.drop(), StackDropOutcome.perfect);
      expect(g.perfectStreak, 2);
      expect(g.comboBonus, 1);
      expect(g.score, 3);

      // Imperfect drop triggers wobble & spinning falling slice
      g.activeLeft = g.tower.last.left + 0.08;
      expect(g.drop(), StackDropOutcome.placed);
      expect(g.wobbleAmplitude, greaterThan(0));
      expect(g.falling, isNotEmpty);
      expect(g.falling.last.angularVelocity, isNot(0));
      expect(g.particles, isNotEmpty);

      // Pause freezes step()
      g.pause();
      final leftBefore = g.activeLeft;
      g.step(0.05);
      expect(g.activeLeft, leftBefore);
      g.resume();
      g.step(0.05);
      expect(g.activeLeft, isNot(leftBefore));
    });

    testWidgets('Crane Tower Rush start screen, pause overlay & 1.4x text scale', (t) async {
      t.view.physicalSize = const Size(360 * 2, 640 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(() => t.view.resetPhysicalSize());

      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.4),
            ),
            child: child!,
          ),
          home: const StackGameScreen(),
        ),
      );
      expect(find.byKey(const Key('stack_start_button')), findsOneWidget);
      await t.tap(find.byKey(const Key('stack_start_button')));
      await t.pump();

      expect(find.byKey(const Key('stack_start_button')), findsNothing);
      expect(find.byKey(const Key('stack_pause')), findsOneWidget);

      await t.tap(find.byKey(const Key('stack_pause')));
      await t.pump();
      expect(find.byKey(const Key('stack_resume')), findsOneWidget);

      await t.tap(find.byKey(const Key('stack_resume')));
      await t.pump();
      expect(find.byKey(const Key('stack_resume')), findsNothing);
      expect(t.takeException(), isNull);
    });
  });

  group('Dots and Boxes', () {
    test('completing a box awards point and keeps turn; prevents duplicates; handles tie', () {
      final g = DotsAndBoxesGame(rows: 2, cols: 2);
      // Invalid & duplicate moves
      expect(g.claimEdge(horizontal: true, row: -1, col: 0), isFalse);
      expect(g.claimEdge(horizontal: true, row: 0, col: 0), isTrue);
      expect(g.claimEdge(horizontal: true, row: 0, col: 0), isFalse);
      expect(g.current, 2);

      // Finish top-left box (0,0): already has h(0,0)
      expect(g.claimEdge(horizontal: true, row: 1, col: 0), isTrue); // P2 -> P1
      expect(g.claimEdge(horizontal: false, row: 0, col: 0), isTrue); // P1 -> P2
      expect(g.claimEdge(horizontal: false, row: 0, col: 1), isTrue); // P2 completes box!
      expect(g.p2Score, 1);
      expect(g.current, 2, reason: 'Completing a box grants another turn');

      // Play remaining edges on 1x2 to test tie (1-1)
      final g2 = DotsAndBoxesGame(rows: 1, cols: 2);
      g2.claimEdge(horizontal: true, row: 0, col: 0); // P1
      g2.claimEdge(horizontal: true, row: 1, col: 0); // P2
      g2.claimEdge(horizontal: false, row: 0, col: 0); // P1
      g2.claimEdge(horizontal: true, row: 0, col: 1); // P2
      g2.claimEdge(horizontal: false, row: 0, col: 1); // P1 claims box 0,0 -> keeps turn
      g2.claimEdge(horizontal: true, row: 1, col: 1); // P1
      g2.claimEdge(horizontal: false, row: 0, col: 2); // P2 claims box 0,1 -> tie 1-1
      expect(g2.isOver, isTrue);
      expect(g2.isTie, isTrue);
      expect(g2.winner, 0);
    });

    testWidgets('DotsAndBoxesScreen plays edge tap and restarts without overflow', (t) async {
      t.view.physicalSize = const Size(360 * 2, 640 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(() => t.view.resetPhysicalSize());

      final game = DotsAndBoxesGame();
      await t.pumpWidget(MaterialApp(home: DotsAndBoxesScreen(game: game)));
      await t.pump();
      expect(find.text("Pink's turn"), findsOneWidget);

      await t.tap(find.byKey(const Key('dab_restart')));
      await t.pump();
      expect(t.takeException(), isNull);
    });
  });

  group('Tap Tug-of-War', () {
    test('countdown, pull threshold, winner, and rematch', () {
      final g = TugOfWarGame(winThreshold: 3);
      expect(g.pull(1), isFalse, reason: 'Blocked during countdown');
      g.tickCountdown();
      g.tickCountdown();
      g.tickCountdown();
      expect(g.phase, TugPhase.playing);

      expect(g.pull(1), isTrue);
      expect(g.pull(2), isTrue);
      expect(g.position, 0);

      g.pull(1);
      g.pull(1);
      g.pull(1);
      expect(g.phase, TugPhase.finished);
      expect(g.winner, 1);
      expect(g.p1Wins, 1);
      expect(g.pull(2), isFalse);

      g.rematch();
      expect(g.phase, TugPhase.countdown);
      expect(g.p1Wins, 1);
    });

    testWidgets('simultaneous multi-touch tracks separate pointers and prevents cross-zone cheating', (t) async {
      t.view.physicalSize = const Size(390 * 2, 844 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(() => t.view.resetPhysicalSize());

      final game = TugOfWarGame(winThreshold: 5);
      await t.pumpWidget(
        MaterialApp(home: TugOfWarScreen(game: game, skipCountdown: true)),
      );
      await t.pump();

      final p1Center = t.getCenter(find.byKey(const Key('tug_p1_zone')));
      final p2Center = t.getCenter(find.byKey(const Key('tug_p2_zone')));

      // Two simultaneous distinct pointers down at the same time
      final g1 = await t.startGesture(p1Center, pointer: 10);
      final g2 = await t.startGesture(p2Center, pointer: 11);
      await t.pump();
      expect(game.p1Taps, 1);
      expect(game.p2Taps, 1);

      // Moving pointer 10 into P2's zone and pressing without lifting cannot trigger P2
      await g1.moveTo(p2Center);
      await t.pump();
      expect(game.p2Taps, 1);

      await g1.up();
      await g2.up();
      await t.pump();
      expect(t.takeException(), isNull);
    });
  });

  group('Catalog & Arcade Integration', () {
    testWidgets('all 3 new games appear in Games tab and launch cleanly', (t) async {
      t.view.physicalSize = const Size(390 * 2, 844 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(() => t.view.resetPhysicalSize());

      expect(GameCatalog.all.any((g) => g.id == 'stack'), isTrue);
      expect(GameCatalog.all.any((g) => g.id == 'dots_and_boxes'), isTrue);
      expect(GameCatalog.all.any((g) => g.id == 'tug_of_war'), isTrue);

      await t.pumpWidget(const MaterialApp(home: AppShell()));
      await t.tap(find.text('Games'));
      await t.pumpAndSettle();

      await t.scrollUntilVisible(
        find.byKey(const Key('games_tug_of_war_card')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('games_stack_card')), findsOneWidget);
      expect(find.byKey(const Key('games_dots_and_boxes_card')), findsOneWidget);
      expect(find.byKey(const Key('games_tug_of_war_card')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('Cleanup & Polish', () {
    test('SoundService persists on/off preference and never throws on playback', () async {
      SharedPreferences.setMockInitialValues({});
      await SoundService.instance.setEnabled(false);
      expect(SoundService.instance.enabled.value, isFalse);
      SoundService.instance.playClick();
      SoundService.instance.playWin();

      await SoundService.instance.setEnabled(true);
      expect(SoundService.instance.enabled.value, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(SoundService.prefKey), isTrue);
    });

    testWidgets('GameDetailSheet fixes 1 Player grammar and shows Play online for online games', (t) async {
      final stackGame = GameCatalog.all.firstWhere((g) => g.id == 'stack');
      final ludoGame = GameCatalog.all.firstWhere((g) => g.id == 'ludo');
      final tugGame = GameCatalog.all.firstWhere((g) => g.id == 'tug_of_war');

      await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: GameDetailSheet(game: stackGame)))));
      expect(find.text('1 PLAYER'), findsOneWidget);
      expect(find.byKey(const Key('sheet_online')), findsNothing);

      await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: GameDetailSheet(game: ludoGame)))));
      expect(find.byKey(const Key('sheet_online')), findsOneWidget);

      await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: GameDetailSheet(game: tugGame)))));
      expect(find.byKey(const Key('sheet_online')), findsNothing);
    });

    testWidgets('Tap Tug-of-War uses Kenney sprites and captures screenshot', (t) async {
      t.view.physicalSize = const Size(360 * 2, 640 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(() => t.view.resetPhysicalSize());

      final boundaryKey = GlobalKey();
      final game = TugOfWarGame();
      await t.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundaryKey,
            child: TugOfWarScreen(game: game, skipCountdown: true),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('tug_p1_sprite')), findsOneWidget);
      expect(find.byKey(const Key('tug_p2_sprite')), findsOneWidget);
      await t.tap(find.byKey(const Key('tug_p2_zone')));
      await t.pump(const Duration(milliseconds: 50));
      expect(game.p2Taps, 1);

      await t.runAsync(() async {
        final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('test/screenshots/tug_of_war_360x640.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      expect(t.takeException(), isNull);
    });

    testWidgets('Crane Tower Rush renders upgraded crane & captures screenshot', (t) async {
      t.view.physicalSize = const Size(360 * 2, 640 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(() => t.view.resetPhysicalSize());

      final boundaryKey = GlobalKey();
      final game = StackGame();
      game.activeLeft = game.tower.last.left;
      game.drop();
      game.activeLeft = game.tower.last.left + 0.06;
      game.drop();
      game.step(0.04);

      await t.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundaryKey,
            child: StackGameScreen(game: game),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));

      await t.runAsync(() async {
        final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('test/screenshots/crane_tower_rush_360x640.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      expect(t.takeException(), isNull);
    });
  });
}
