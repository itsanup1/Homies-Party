import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Singleton cache of pre-decoded [ui.Image] sprites from `assets/bounce/art/`.
/// Ensures zero per-frame image decoding or allocation during 60 fps gameplay.
class BounceArtAtlas {
  BounceArtAtlas._();
  static final BounceArtAtlas instance = BounceArtAtlas._();

  static const String _base = 'assets/bounce/art/';

  static const List<String> spriteKeys = [
    'sun',
    'cloud_1',
    'cloud_2',
    'cloud_3',
    'foliage_far',
    'foliage_mid',
    'ground_tile',
    'platform_stone',
    'platform_moving',
    'platform_collapsing',
    'arch_mossy',
    'pillar_tiki_1',
    'pillar_tiki_2',
    'boulder_stack',
    'bush_1',
    'bush_2',
    'moss_tuft',
    'grass_tuft',
    'crate',
    'rotating_cross',
    'rope_tile',
    'tiki_enemy_0',
    'tiki_enemy_1',
    'tiki_enemy_2',
    'star',
    'heart',
    'heart_empty',
    'hud_hearts_frame',
    'hud_star_bar_frame',
    'btn_pause',
    'btn_hex_left',
    'btn_hex_right',
    'btn_hex_jump',
  ];

  final Map<String, ui.Image> _images = {};
  final ValueNotifier<int> version = ValueNotifier<int>(0);
  Future<void>? _loadingFuture;

  bool get isLoaded => _images.length == spriteKeys.length;

  ui.Image? operator [](String key) => _images[key];

  /// Loads and decodes all sprites once. Safe to call multiple times.
  Future<void> preload() {
    if (isLoaded) return Future.value();
    return _loadingFuture ??= _loadAll();
  }

  Future<void> _loadAll() async {
    try {
      await Future.wait(
        spriteKeys.map((key) async {
          if (_images.containsKey(key)) return;
          final data = await rootBundle.load('$_base$key.png');
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          final frame = await codec.getNextFrame();
          _images[key] = frame.image;
        }),
      );
      version.value++;
    } catch (_) {
      // Allow graceful fallback if assets are unavailable in isolated unit tests.
    } finally {
      _loadingFuture = null;
    }
  }
}
