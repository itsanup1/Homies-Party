import 'dart:io';
import 'dart:ui' as ui;

import 'package:classic_ludo/stack/stack_game_screen.dart';
import 'package:classic_ludo/stack/stack_logic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('StackGame progressive collapse animates individual sections to ground', () {
    final g = StackGame();
    // Stack 4 floors
    for (int i = 0; i < 4; i++) {
      g.activeLeft = g.tower.last.left;
      expect(g.drop(), StackDropOutcome.perfect);
    }
    expect(g.tower.length, 5);

    // Miss completely to trigger collapse
    g.activeLeft = 0.0;
    g.activeWidth = 0.1;
    expect(g.drop(), StackDropOutcome.missed);
    expect(g.isOver, isTrue);
    expect(g.collapsedSections.length, 4);

    // Step simulation and verify sections tilt, fall, and settle
    for (int i = 0; i < 40; i++) {
      g.step(0.03);
    }
    expect(g.collapsedSections.any((c) => c.dy > 0), isTrue);
    expect(g.collapsedSections.any((c) => c.angle.abs() > 0.1), isTrue);
  });

  for (final size in const [Size(360, 640), Size(390, 844), Size(412, 923)]) {
    testWidgets('StackGameScreen renders cleanly without overflow on ${size.width.toInt()}x${size.height.toInt()}', (t) async {
      t.view.physicalSize = Size(size.width * 2, size.height * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      final game = StackGame();
      game.activeLeft = game.tower.last.left;
      game.drop();
      await t.pumpWidget(MaterialApp(home: StackGameScreen(game: game)));
      await t.pump(const Duration(milliseconds: 50));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Captures progressive building collapse screenshot', (t) async {
    t.view.physicalSize = const Size(360 * 2, 640 * 2);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);

    final boundaryKey = GlobalKey();
    final game = StackGame();
    for (int i = 0; i < 4; i++) {
      game.activeLeft = game.tower.last.left;
      game.drop();
    }
    game.activeLeft = 0.0;
    game.activeWidth = 0.15;
    game.drop();
    for (int i = 0; i < 10; i++) {
      game.step(0.03);
    }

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
      File('test/screenshots/crane_tower_collapse_360x640.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    expect(t.takeException(), isNull);
  });
}
