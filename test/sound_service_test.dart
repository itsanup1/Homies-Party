import 'dart:io';

import 'package:classic_ludo/catalog/game_catalog.dart';
import 'package:classic_ludo/services/sound_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every SoundService sound ID exists on disk and is declared in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('assets/games/audio/sfx/'));

    expect(SoundService.soundAssets.length, greaterThanOrEqualTo(100));

    int totalBytes = 0;
    for (final entry in SoundService.soundAssets.entries) {
      final file = File('assets/${entry.value}');
      expect(
        file.existsSync(),
        isTrue,
        reason: 'Missing synthesized WAV for ${entry.key}: ${file.path}',
      );
      totalBytes += file.lengthSync();
    }

    // Total synthesized WAV size must stay under 8 MB.
    expect(totalBytes, lessThan(8 * 1024 * 1024));
  });

  test('SoundService never throws in headless test environment', () async {
    final s = SoundService.instance;
    await s.init();
    await s.preloadGame('ludo');
    await s.play('ludo_step_v1');
    s.playVariant('carrom_clack_med', 4);
    s.playIntensity('carrom_flick', 0.85);
    s.playEscalating('stack_perfect', 3, 6);
    s.playClick();
    s.playTap();
    s.playSwitch();
    s.playDrop();
    s.playPerfect();
    s.playMiss();
    s.playThrow();
    s.playWin();
    await s.setEnabled(false);
    await s.play('app_win');
    await s.setEnabled(true);
    await s.stopAll();
  });

  testWidgets('every game launch screen in GameCatalog builds cleanly', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final game in GameCatalog.all) {
      await tester.pumpWidget(MaterialApp(home: game.launch()));
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Game ${game.id} threw on initial build',
      );
    }
    // Pump an empty widget at the end so any game timers/tickers dispose cleanly.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
