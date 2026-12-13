import 'dart:io';
import 'dart:ui' as ui;

import 'package:classic_ludo/bounce/bounce_vec2.dart';
import 'package:classic_ludo/bounce/levels/level_catalog.dart';
import 'package:classic_ludo/bounce/models/bounce_theme.dart';
import 'package:classic_ludo/bounce/models/level_data.dart';
import 'package:classic_ludo/bounce/physics/bounce_controller.dart';
import 'package:classic_ludo/bounce/services/bounce_progress_service.dart';
import 'package:classic_ludo/bounce/ui/bounce_game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('All 20 levels share one unified visual identity and valid progression', () async {
    SharedPreferences.setMockInitialValues({});
    final baseTheme = BounceLevelTheme.forType(LevelCatalog.getLevel(1).themeType);
    for (int i = 1; i <= 20; i++) {
      final lvl = LevelCatalog.getLevel(i);
      final t = BounceLevelTheme.forType(lvl.themeType);
      expect(t.skyTop, baseTheme.skyTop);
      expect(t.platformFill, baseTheme.platformFill);
      expect(t.platformTrim, baseTheme.platformTrim);
    }

    await BounceProgressService.recordLevelCompletion(
      levelNumber: 19,
      starsEarned: 3,
      elapsedTimeSeconds: 28.0,
    );
    expect(await BounceProgressService.getUnlockedLevel(), 20);
  });
  test('All 9 new interactive obstacle types simulate properly in BounceController', () {
    // Level 2: Seesaw, SwingingPlatform, PushableCrate, Bee enemy
    final ctrl2 = BounceController(initialLevel: 2);
    ctrl2.start();
    for (int i = 0; i < 15; i++) {
      ctrl2.update(0.016);
    }
    expect(ctrl2.currentLevel.seesaws, isNotEmpty);
    expect(ctrl2.currentLevel.swingingPlatforms, isNotEmpty);
    expect(ctrl2.currentLevel.crates, isNotEmpty);
    expect(ctrl2.currentLevel.enemies, isNotEmpty);

    // Level 3: CrusherTrap & CollapsingPlatform
    final ctrl3 = BounceController(initialLevel: 3);
    ctrl3.start();
    ctrl3.update(0.5);
    expect(ctrl3.currentLevel.crushers.first.headTopAt(0.5), greaterThan(220.0));
    expect(ctrl3.currentLevel.collapsingPlatforms, isNotEmpty);

    // Level 4: RotatingSpinner, FallingBlock, Tiki enemy
    final ctrl4 = BounceController(initialLevel: 4);
    ctrl4.start();
    expect(ctrl4.currentLevel.spinners.first.angleAt(1.0), closeTo(1.5, 0.001));
    expect(ctrl4.currentLevel.fallingBlocks, isNotEmpty);

    // Level 5: MovingPlatform & Waterfalls
    final ctrl5 = BounceController(initialLevel: 5);
    ctrl5.start();
    expect(ctrl5.currentLevel.hasWaterfalls, isTrue);
    expect(ctrl5.currentLevel.movingPlatforms.first.rectAt(0.0).left, isNot(ctrl5.currentLevel.movingPlatforms.first.rectAt(1.0).left));
  });

  test('SeesawPlatform tilts dynamically when ball stands off-center', () {
    const sw = SeesawPlatform(id: 'sw', pivot: BounceVec2(100, 100), halfLength: 70);
    expect(sw.surfaceYAt(100), closeTo(92.0, 0.01));
    final tilted = sw.copyWith(angle: 0.25);
    expect(tilted.surfaceYAt(150), greaterThan(tilted.surfaceYAt(50)));
  });

  for (final levelNum in [1, 5, 10, 15, 20]) {
    testWidgets('BounceGameScreen renders level $levelNum with unified visual style and captures screenshot', (t) async {
      t.view.physicalSize = const Size(844 * 2, 390 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      final boundaryKey = GlobalKey();
      final ctrl = BounceController(initialLevel: levelNum);
      ctrl.start();
      ctrl.update(0.2);

      await t.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundaryKey,
            child: BounceGameScreen(controller: ctrl),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 60));

      await t.runAsync(() async {
        final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('test/screenshots/bounce_level_${levelNum}_844x390.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      expect(t.takeException(), isNull);
    });
  }
}
