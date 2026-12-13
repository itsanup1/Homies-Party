import 'package:classic_ludo/tug_of_war/tug_of_war_logic.dart';
import 'package:classic_ludo/tug_of_war/tug_of_war_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TugOfWarGame timer and power boost mechanics work accurately', () {
    final g = TugOfWarGame(winThreshold: 10, matchDurationSeconds: 5);
    g.startNow();
    expect(g.secondsRemaining, 5);

    // 3 pulls charge power >= 0.35 (3 * 0.14 = 0.42)
    expect(g.pull(1), isTrue);
    expect(g.pull(1), isTrue);
    expect(g.pull(1), isTrue);
    expect(g.p1Power, greaterThanOrEqualTo(0.35));
    expect(g.activatePower(1), isTrue);
    expect(g.p1PowerActive, isTrue);

    // Boosted pull moves by 2 instead of 1
    final posBefore = g.position;
    g.pull(1);
    expect(g.position, posBefore - 2);

    // Timer ticks down to 0 and awards win to leading team (Red = 1)
    for (int i = 0; i < 5; i++) {
      g.tickMatchTimer();
    }
    expect(g.secondsRemaining, 0);
    expect(g.phase, TugPhase.finished);
    expect(g.winner, 1);
  });

  for (final size in const [
    Size(360, 640),
    Size(390, 844),
    Size(412, 923),
    Size(844, 390),
  ]) {
    testWidgets('TugOfWarScreen renders cleanly without overflow on ${size.width.toInt()}x${size.height.toInt()}', (t) async {
      t.view.physicalSize = Size(size.width * 2, size.height * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      final game = TugOfWarGame(winThreshold: 5);
      await t.pumpWidget(
        MaterialApp(home: TugOfWarScreen(game: game, skipCountdown: true)),
      );
      await t.pump(const Duration(milliseconds: 80));

      expect(find.text('RED TEAM'), findsOneWidget);
      expect(find.text('BLUE TEAM'), findsOneWidget);
      expect(find.text('STRENGTH METER'), findsOneWidget);
      expect(find.byKey(const Key('tug_p1_zone')), findsOneWidget);
      expect(find.byKey(const Key('tug_p2_zone')), findsOneWidget);

      // Tap both sides and verify state updates
      await t.tap(find.byKey(const Key('tug_p2_zone')));
      await t.pump(const Duration(milliseconds: 50));
      expect(game.p2Taps, 1);
      expect(t.takeException(), isNull);
    });
  }
}
