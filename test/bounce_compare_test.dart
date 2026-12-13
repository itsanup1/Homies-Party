import 'dart:io';
import 'dart:ui' as ui;

import 'package:classic_ludo/bounce/bounce_vec2.dart';
import 'package:classic_ludo/bounce/levels/level_catalog.dart';
import 'package:classic_ludo/bounce/physics/bounce_controller.dart';
import 'package:classic_ludo/bounce/ui/bounce_art_atlas.dart';
import 'package:classic_ludo/bounce/ui/bounce_game_screen.dart';
import 'package:classic_ludo/bounce/ui/bounce_sprite_world_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _captureLevelAtSize(
  WidgetTester tester, {
  required int levelNumber,
  required Size size,
  required String outPath,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;

  final controller = BounceController(initialLevel: levelNumber);
  controller.start();

  final key = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: BounceGameScreen(
          controller: controller,
          initialLevel: levelNumber,
        ),
      ),
    ),
  );

  // Preload ui.Image atlas + Image.asset HUD sprites in real async context
  await tester.runAsync(() async {
    await BounceArtAtlas.instance.preload();
    final ctx = key.currentContext;
    if (ctx != null) {
      for (final asset in const [
        'assets/bounce/art/hud_hearts_frame.png',
        'assets/bounce/art/hud_star_bar_frame.png',
        'assets/bounce/art/heart.png',
        'assets/bounce/art/heart_empty.png',
        'assets/bounce/art/star.png',
        'assets/bounce/art/btn_pause.png',
        'assets/bounce/art/btn_hex_left.png',
        'assets/bounce/art/btn_hex_right.png',
        'assets/bounce/art/btn_hex_jump.png',
      ]) {
        await precacheImage(AssetImage(asset), ctx);
      }
    }
  });

  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 120));

  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1.0));
  final byteData = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );

  final file = File(outPath);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(byteData!.buffer.asUint8List());

  await tester.pumpWidget(const SizedBox.shrink());
  controller.dispose();
  tester.view.resetPhysicalSize();
  tester.view.resetDevicePixelRatio();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Capture Bounce sprite screenshots at 844x390 and 412x915', (tester) async {
    const levels = [1, 5, 10, 15, 20];
    for (final lvl in levels) {
      await _captureLevelAtSize(
        tester,
        levelNumber: lvl,
        size: const Size(844, 390),
        outPath: 'test/screenshots/bounce_compare/level_${lvl}_844x390.png',
      );
      await _captureLevelAtSize(
        tester,
        levelNumber: lvl,
        size: const Size(412, 915),
        outPath: 'test/screenshots/bounce_compare/level_${lvl}_412x915.png',
      );
    }
    expect(BounceArtAtlas.instance.isLoaded, isTrue);
  });

  testWidgets('Frame-time check for BounceSpriteWorldPainter stays under 16.6ms', (tester) async {
    await tester.runAsync(() => BounceArtAtlas.instance.preload());
    final controller = BounceController(initialLevel: 10);
    controller.start();

    final sw = Stopwatch()..start();
    const frames = 60;
    for (int i = 0; i < frames; i++) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = BounceSpriteWorldPainter(
        level: LevelCatalog.getLevel(10),
        ball: controller.ballState,
        cameraOffset: BounceVec2(i * 4.0, 0),
        elapsedTime: i * 0.016,
      );
      painter.paint(canvas, const Size(844, 390));
      final pic = recorder.endRecording();
      pic.dispose();
    }
    sw.stop();
    controller.dispose();

    final avgMs = sw.elapsedMicroseconds / 1000.0 / frames;
    // ignore: avoid_print
    print('BounceSpriteWorldPainter avg frame record time: ${avgMs.toStringAsFixed(3)} ms');
    expect(avgMs, lessThan(16.6));
  });
}
