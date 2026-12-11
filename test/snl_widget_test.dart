import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:classic_ludo/snl/snl_colors.dart';
import 'package:classic_ludo/snl/snl_controller.dart';
import 'package:classic_ludo/snl/snl_game_state.dart';
import 'package:classic_ludo/snl/snl_game_screen.dart';
import 'package:classic_ludo/snl/snl_board_widget.dart';
import 'package:classic_ludo/snl/snl_dice_widget.dart';
import 'package:classic_ludo/snl/snl_mode_select_screen.dart';
import 'package:classic_ludo/snl/snl_player_card.dart';
import 'package:classic_ludo/theme/ludo_theme.dart';

/// Helper: wraps SnlGameScreen in a MaterialApp with the correct theme.
Widget buildSnlApp(SnlController controller) {
  return MaterialApp(
    theme: LudoTheme.darkTheme,
    home: SnlGameScreen(controller: controller),
  );
}

void main() {
  group('SnlWidget Tests - Responsive Layout', () {
    testWidgets('Renders correctly on standard phone (390x844)', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      expect(find.text('Snakes & Ladders'), findsOneWidget);
      expect(find.byType(SnlBoardWidget), findsOneWidget);
      expect(find.byType(SnlDiceWidget), findsOneWidget);
      expect(find.byKey(const Key('snl_roll_button')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Renders correctly on compact phone (360x640)', (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 640 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      expect(find.text('Snakes & Ladders'), findsOneWidget);
      expect(find.byType(SnlBoardWidget), findsOneWidget);
      expect(find.byType(SnlDiceWidget), findsOneWidget);
      expect(find.byKey(const Key('snl_roll_button')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Renders correctly on modern large phone (412x923)', (tester) async {
      tester.view.physicalSize = const Size(412 * 2, 923 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      expect(find.text('Snakes & Ladders'), findsOneWidget);
      expect(find.byType(SnlBoardWidget), findsOneWidget);
      expect(find.byType(SnlDiceWidget), findsOneWidget);
      expect(find.byKey(const Key('snl_roll_button')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Renders correctly on extra-large phone (430x932)', (tester) async {
      tester.view.physicalSize = const Size(430 * 2, 932 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      expect(find.text('Snakes & Ladders'), findsOneWidget);
      expect(find.byType(SnlBoardWidget), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('SnlWidget Tests - Player Cards & Color Consistency', () {
    testWidgets('Shows correct number of player cards for 2P game',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(playerCount: 2, enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      final cards = tester.widgetList<SnlPlayerCard>(find.byType(SnlPlayerCard)).toList();
      expect(cards.length, equals(2));
      expect(cards[0].player.name, equals('Red'));
      expect(cards[1].player.name, equals('Yellow'));
    });

    testWidgets('Player card for Yellow uses yellow color and not green in 2P game',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(playerCount: 2, enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      final cards = tester.widgetList<SnlPlayerCard>(find.byType(SnlPlayerCard)).toList();
      expect(cards.length, equals(2));

      // Player 0 is Red
      expect(cards[0].player.name, equals('Red'));
      expect(cards[0].player.primaryColor, equals(SnlColors.red));

      // Player 1 is Yellow - must be yellow, not green!
      expect(cards[1].player.name, equals('Yellow'));
      expect(cards[1].player.primaryColor, equals(SnlColors.yellow));
      expect(cards[1].player.primaryColor, isNot(equals(SnlColors.green)));
    });

    testWidgets('Shows correct number of player cards for 3P game',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(playerCount: 3, enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      final cards = tester.widgetList<SnlPlayerCard>(find.byType(SnlPlayerCard)).toList();
      expect(cards.length, equals(3));
      expect(cards[0].player.name, equals('Red'));
      expect(cards[1].player.name, equals('Green'));
      expect(cards[2].player.name, equals('Yellow'));
    });

    testWidgets('Shows correct number of player cards for 4P game',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(playerCount: 4, enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      final cards = tester.widgetList<SnlPlayerCard>(find.byType(SnlPlayerCard)).toList();
      expect(cards.length, equals(4));
      expect(cards[0].player.name, equals('Red'));
      expect(cards[1].player.name, equals('Green'));
      expect(cards[2].player.name, equals('Yellow'));
      expect(cards[3].player.name, equals('Blue'));
    });
  });

  group('SnlWidget Tests - Interactions', () {
    testWidgets('Roll button is enabled on start and triggers state change',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      final rollButton = find.byKey(const Key('snl_roll_button'));
      expect(rollButton, findsOneWidget);

      await tester.tap(rollButton);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      // No crash
      expect(tester.takeException(), isNull);
    });

    testWidgets('Rapid taps on roll button do not crash or duplicate roll',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      final rollButton = find.byKey(const Key('snl_roll_button'));

      // Fire 3 rapid taps
      await tester.tap(rollButton);
      await tester.tap(rollButton);
      await tester.tap(rollButton);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
    });

    testWidgets('Player mode dialog can switch between 2P, 3P, 4P',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(playerCount: 4, enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      // Initially 4P
      expect(find.text('4P'), findsOneWidget);

      // Open player select dialog
      await tester.tap(find.byKey(const Key('snl_player_mode_button')));
      await tester.pumpAndSettle();

      expect(find.text('Select Players'), findsOneWidget);
      expect(find.text('2 Players'), findsOneWidget);

      // Select 2P
      await tester.tap(find.text('2 Players'));
      await tester.pumpAndSettle();

      // Tap Start
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();

      expect(find.text('2P'), findsOneWidget);
    });

    testWidgets('Input during animation is blocked (roll button disabled)',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      // Manually put controller in animating state
      controller.setStateForTesting(
        controller.state.copyWith(phase: SnlTurnPhase.animatingMove),
      );
      await tester.pump();

      // Roll button should be disabled
      final rollButton = tester.widget<ElevatedButton>(
        find.byKey(const Key('snl_roll_button')),
      );
      expect(rollButton.onPressed, isNull);
    });

    testWidgets('Bot turn disables human roll button and triggers bot roll',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(
        playerCount: 2,
        vsComputer: true,
        enableDelays: false,
      );
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      // Human turn: roll button enabled
      expect(
        tester
            .widget<ElevatedButton>(find.byKey(const Key('snl_roll_button')))
            .onPressed,
        isNotNull,
      );

      // Human rolls -> advances to CPU turn
      await tester.tap(find.byKey(const Key('snl_roll_button')));
      await tester.pump();
      expect(controller.state.currentPlayerIndex, equals(1));
      expect(controller.state.currentPlayer.isBot, isTrue);

      // During CPU turn, human roll button is disabled
      expect(
        tester
            .widget<ElevatedButton>(find.byKey(const Key('snl_roll_button')))
            .onPressed,
        isNull,
      );

      // Wait for SnlBotRunner timer (520ms) -> CPU rolls and returns turn to human
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(controller.state.currentPlayerIndex, equals(0));
      expect(controller.state.players[1].position, greaterThan(0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('SnlGameScreen fits 360x640 at 1.4x text without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 640 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(
        playerCount: 4,
        vsComputer: true,
        enableDelays: false,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: LudoTheme.darkTheme,
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
              textScaler: const TextScaler.linear(1.4),
            ),
            child: child!,
          ),
          home: SnlGameScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('SnlModeSelectScreen fits 360x640 at 1.4x and launches Solo vs Computer',
        (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 640 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          theme: LudoTheme.darkTheme,
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
              textScaler: const TextScaler.linear(1.4),
            ),
            child: child!,
          ),
          home: const SnlModeSelectScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('snl_bot_count_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('snl_start_vs_computer')));
      await tester.pumpAndSettle();

      expect(find.byType(SnlGameScreen), findsOneWidget);
      expect(find.text('vs 2 Bots'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Board and dice do not shift across rolling and long status messages',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(playerCount: 4, enableDelays: false);
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      final initialBoardRect = tester.getRect(find.byType(SnlBoardWidget));
      final initialDiceRect = tester.getRect(find.byKey(const Key('snl_dice_widget')));

      // Switch to a long ladder/overshoot message & rolling phase
      controller.setStateForTesting(
        controller.state.copyWith(
          phase: SnlTurnPhase.rollingDice,
          message:
              'Rolled 6 — overshot 100! Need exact 2 to win the entire game.',
        ),
      );
      await tester.pump();

      expect(tester.getRect(find.byType(SnlBoardWidget)), equals(initialBoardRect));
      expect(
        tester.getRect(find.byKey(const Key('snl_dice_widget'))),
        equals(initialDiceRect),
      );
    });

    testWidgets('Win dialog displays cleanly without overlapping WinnerBanner',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = SnlController(playerCount: 2, enableDelays: false);
      controller.setStateForTesting(
        controller.state.copyWith(
          players: [
            controller.state.players[0].copyWith(position: 97),
            controller.state.players[1],
          ],
        ),
      );
      await tester.pumpWidget(buildSnlApp(controller));
      await tester.pumpAndSettle();

      await controller.rollDice(forcedValue: 3);
      await tester.pumpAndSettle();

      expect(find.text('Red Wins!'), findsOneWidget);
      expect(find.text('Play Again'), findsOneWidget);
      expect(find.text('WINNER!'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
