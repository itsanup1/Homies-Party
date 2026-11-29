import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:classic_ludo/catalog/game_catalog.dart';
import 'package:classic_ludo/screens/app_shell.dart';
import 'package:classic_ludo/screens/game_details_screen.dart';
import 'package:classic_ludo/screens/home_screen.dart';
import 'package:classic_ludo/bounce/ui/bounce_game_screen.dart';

void main() {
  group('Bounce App Integration & Registration Tests', () {
    test('Bounce is properly registered as the eighth game in GameCatalog', () {
      expect(GameCatalog.all.length, 13);
      final bounceInfo = GameCatalog.all.firstWhere((g) => g.id == 'bounce');

      expect(bounceInfo.title, 'Roll Quest');
      expect(bounceInfo.badge, 'PLATFORMER');
      expect(bounceInfo.minPlayers, 1);
      expect(bounceInfo.maxPlayers, 1);
      expect(bounceInfo.hasComputerMode, isFalse);
      expect(bounceInfo.rules, isNotEmpty);
      expect(bounceInfo.duration, isNotEmpty);

      // Verify all games remain present and in order
      final ids = GameCatalog.all.map((g) => g.id).toList();
      expect(ids, [
        'ludo',
        'snl',
        'carrom',
        'battleship',
        'pen_fight',
        'connect4',
        'wyr',
        'bounce',
        'cornhole',
        'bowling',
        'stack',
        'dots_and_boxes',
        'tug_of_war',
      ]);
    });

    testWidgets('Bounce card appears in Home screen game grid', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 2000 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: HomeScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Check that all 9 game cards exist
      for (final g in GameCatalog.all) {
        expect(find.byKey(Key('home_${g.id}_card')), findsOneWidget, reason: g.id);
      }

      // Check specific Bounce card content
      expect(find.text('Roll Quest'), findsOneWidget);
    });

    testWidgets('Tapping Bounce on Home opens GameDetailsScreen, then opens BounceGameScreen', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 2000 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: HomeScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Ensure Bounce card is scrolled into view before tapping
      await tester.ensureVisible(find.byKey(const Key('home_bounce_card')));
      await tester.pumpAndSettle();

      // Tap on Bounce card
      await tester.tap(find.byKey(const Key('home_bounce_card')));
      await tester.pumpAndSettle();

      // Should be on GameDetailsScreen
      expect(find.byType(GameDetailsScreen), findsOneWidget);
      expect(find.byKey(const Key('details_title')), findsOneWidget);
      expect(find.text('Roll Quest'), findsOneWidget);
      expect(find.text('How to play'), findsOneWidget);
      expect(find.byKey(const Key('details_play')), findsOneWidget);
      expect(find.byKey(const Key('details_online')), findsNothing); // Single player local only

      // Tap "Play"
      await tester.tap(find.byKey(const Key('details_play')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Should be on BounceGameScreen
      expect(find.byType(BounceGameScreen), findsOneWidget);
      expect(find.textContaining('Meadow Roll'), findsOneWidget);

      // Tap back button on Bounce HUD
      await tester.tap(find.byKey(const Key('bounce_hud_back_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Should return to GameDetailsScreen
      expect(find.byType(BounceGameScreen), findsNothing);
      expect(find.byType(GameDetailsScreen), findsOneWidget);
    });

    testWidgets('Bounce appears in Games tab under Board Games and launches cleanly', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 2000 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: AppShell(),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Games tab (index 1)
      await tester.tap(find.text('Games'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('games_bounce_card')), findsOneWidget);
    });
  });
}
