import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Safe, non-blocking SFX player backed by Kenney CC0 .ogg assets and a
/// persisted on/off preference (`sound_enabled`). Never throws on missing
/// platform audio channels (e.g. headless widget tests).
class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  static const String prefKey = 'sound_enabled';

  final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
  bool _loaded = false;
  AudioPlayer? _player;

  Future<void> init() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(prefKey) ?? true;
    } catch (_) {
      // Keep default true if SharedPreferences is unavailable.
    }
  }

  Future<void> setEnabled(bool value) async {
    enabled.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefKey, value);
    } catch (_) {
      // Ignore storage errors in restricted environments.
    }
  }

  Future<void> _play(String assetRelativeToAssetsDir) async {
    if (!_loaded) {
      await init();
    }
    if (!enabled.value) return;
    try {
      _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      await _player!.stop();
      await _player!.play(AssetSource(assetRelativeToAssetsDir));
    } catch (_) {
      // Never crash if audio hardware/plugin is unavailable (e.g. tests).
    }
  }

  void playClick() => _play('games/audio/kenney_ui-pack/click-a.ogg');
  void playTap() => _play('games/audio/kenney_ui-pack/tap-a.ogg');
  void playSwitch() => _play('games/audio/kenney_ui-pack/switch-a.ogg');
  void playDrop() => _play('games/audio/kenney_new-platformer-pack/sfx_bump.ogg');
  void playPerfect() => _play('games/audio/kenney_new-platformer-pack/sfx_coin.ogg');
  void playMiss() => _play('games/audio/kenney_new-platformer-pack/sfx_hurt.ogg');
  void playThrow() => _play('games/audio/kenney_new-platformer-pack/sfx_throw.ogg');
  void playWin() => _play('games/audio/kenney_new-platformer-pack/sfx_magic.ogg');
}
