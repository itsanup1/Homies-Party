import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Safe, non-blocking, pooled SFX player backed by original synthesized WAV
/// assets (`assets/games/audio/sfx/`) and a persisted on/off preference
/// (`sound_enabled`). Never throws on missing platform audio channels
/// (e.g. headless widget tests).
class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  static const String prefKey = 'sound_enabled';
  static const int _poolSize = 6;
  static const int _debounceMs = 24;

  final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
  final Random _rng = Random();
  final List<AudioPlayer> _pool = <AudioPlayer>[];
  final Map<String, int> _lastPlayedMs = <String, int>{};
  final Set<String> _preloaded = <String>{};

  bool _loaded = false;
  bool _audioChecked = false;
  bool _audioAvailable = false;
  int _poolIdx = 0;

  /// Per-game mix balance multipliers so all games sit evenly in the mix.
  static const Map<String, double> gameBalance = <String, double>{
    'app': 0.85,
    'ludo': 0.95,
    'snl': 0.92,
    'carrom': 0.90,
    'battleship': 0.95,
    'pen': 0.92,
    'connect4': 0.92,
    'party': 0.90,
    'bounce': 0.90,
    'cornhole': 0.96,
    'bowling': 0.95,
    'stack': 0.94,
    'tug': 0.92,
    'dots': 0.90,
  };

  /// All 179 synthesized sound IDs mapped to their asset path relative to `assets/`.
  static const Map<String, String> soundAssets = <String, String>{
    // App-wide UI
    'app_click_v1': 'games/audio/sfx/app_click_v1.wav',
    'app_click_v2': 'games/audio/sfx/app_click_v2.wav',
    'app_click_v3': 'games/audio/sfx/app_click_v3.wav',
    'app_click_v4': 'games/audio/sfx/app_click_v4.wav',
    'app_tab_v1': 'games/audio/sfx/app_tab_v1.wav',
    'app_tab_v2': 'games/audio/sfx/app_tab_v2.wav',
    'app_start': 'games/audio/sfx/app_start.wav',
    'app_win': 'games/audio/sfx/app_win.wav',
    'app_lose': 'games/audio/sfx/app_lose.wav',

    // Ludo
    'ludo_step_v1': 'games/audio/sfx/ludo_step_v1.wav',
    'ludo_step_v2': 'games/audio/sfx/ludo_step_v2.wav',
    'ludo_step_v3': 'games/audio/sfx/ludo_step_v3.wav',
    'ludo_step_v4': 'games/audio/sfx/ludo_step_v4.wav',
    'ludo_dice_v1': 'games/audio/sfx/ludo_dice_v1.wav',
    'ludo_dice_v2': 'games/audio/sfx/ludo_dice_v2.wav',
    'ludo_dice_v3': 'games/audio/sfx/ludo_dice_v3.wav',
    'ludo_dice_v4': 'games/audio/sfx/ludo_dice_v4.wav',
    'ludo_capture': 'games/audio/sfx/ludo_capture.wav',
    'ludo_home': 'games/audio/sfx/ludo_home.wav',
    'ludo_start': 'games/audio/sfx/ludo_start.wav',
    'ludo_win': 'games/audio/sfx/ludo_win.wav',
    'ludo_lose': 'games/audio/sfx/ludo_lose.wav',

    // Snakes & Ladders
    'snl_step_v1': 'games/audio/sfx/snl_step_v1.wav',
    'snl_step_v2': 'games/audio/sfx/snl_step_v2.wav',
    'snl_step_v3': 'games/audio/sfx/snl_step_v3.wav',
    'snl_step_v4': 'games/audio/sfx/snl_step_v4.wav',
    'snl_dice_v1': 'games/audio/sfx/snl_dice_v1.wav',
    'snl_dice_v2': 'games/audio/sfx/snl_dice_v2.wav',
    'snl_dice_v3': 'games/audio/sfx/snl_dice_v3.wav',
    'snl_dice_v4': 'games/audio/sfx/snl_dice_v4.wav',
    'snl_snake': 'games/audio/sfx/snl_snake.wav',
    'snl_ladder_1': 'games/audio/sfx/snl_ladder_1.wav',
    'snl_ladder_2': 'games/audio/sfx/snl_ladder_2.wav',
    'snl_ladder_3': 'games/audio/sfx/snl_ladder_3.wav',
    'snl_ladder_4': 'games/audio/sfx/snl_ladder_4.wav',
    'snl_ladder_5': 'games/audio/sfx/snl_ladder_5.wav',
    'snl_ladder_6': 'games/audio/sfx/snl_ladder_6.wav',
    'snl_start': 'games/audio/sfx/snl_start.wav',
    'snl_win': 'games/audio/sfx/snl_win.wav',
    'snl_lose': 'games/audio/sfx/snl_lose.wav',

    // Carrom
    'carrom_flick_soft': 'games/audio/sfx/carrom_flick_soft.wav',
    'carrom_flick_med': 'games/audio/sfx/carrom_flick_med.wav',
    'carrom_flick_hard': 'games/audio/sfx/carrom_flick_hard.wav',
    'carrom_clack_soft_v1': 'games/audio/sfx/carrom_clack_soft_v1.wav',
    'carrom_clack_soft_v2': 'games/audio/sfx/carrom_clack_soft_v2.wav',
    'carrom_clack_soft_v3': 'games/audio/sfx/carrom_clack_soft_v3.wav',
    'carrom_clack_soft_v4': 'games/audio/sfx/carrom_clack_soft_v4.wav',
    'carrom_clack_med_v1': 'games/audio/sfx/carrom_clack_med_v1.wav',
    'carrom_clack_med_v2': 'games/audio/sfx/carrom_clack_med_v2.wav',
    'carrom_clack_med_v3': 'games/audio/sfx/carrom_clack_med_v3.wav',
    'carrom_clack_med_v4': 'games/audio/sfx/carrom_clack_med_v4.wav',
    'carrom_clack_hard_v1': 'games/audio/sfx/carrom_clack_hard_v1.wav',
    'carrom_clack_hard_v2': 'games/audio/sfx/carrom_clack_hard_v2.wav',
    'carrom_clack_hard_v3': 'games/audio/sfx/carrom_clack_hard_v3.wav',
    'carrom_clack_hard_v4': 'games/audio/sfx/carrom_clack_hard_v4.wav',
    'carrom_pocket': 'games/audio/sfx/carrom_pocket.wav',
    'carrom_queen': 'games/audio/sfx/carrom_queen.wav',
    'carrom_foul': 'games/audio/sfx/carrom_foul.wav',
    'carrom_start': 'games/audio/sfx/carrom_start.wav',
    'carrom_win': 'games/audio/sfx/carrom_win.wav',
    'carrom_lose': 'games/audio/sfx/carrom_lose.wav',

    // Battleship
    'battleship_sonar': 'games/audio/sfx/battleship_sonar.wav',
    'battleship_cannon': 'games/audio/sfx/battleship_cannon.wav',
    'battleship_miss': 'games/audio/sfx/battleship_miss.wav',
    'battleship_hit': 'games/audio/sfx/battleship_hit.wav',
    'battleship_sink': 'games/audio/sfx/battleship_sink.wav',
    'battleship_start': 'games/audio/sfx/battleship_start.wav',
    'battleship_win': 'games/audio/sfx/battleship_win.wav',
    'battleship_lose': 'games/audio/sfx/battleship_lose.wav',

    // Pen Fight
    'pen_flick_soft': 'games/audio/sfx/pen_flick_soft.wav',
    'pen_flick_med': 'games/audio/sfx/pen_flick_med.wav',
    'pen_flick_hard': 'games/audio/sfx/pen_flick_hard.wav',
    'pen_clatter_v1': 'games/audio/sfx/pen_clatter_v1.wav',
    'pen_clatter_v2': 'games/audio/sfx/pen_clatter_v2.wav',
    'pen_clatter_v3': 'games/audio/sfx/pen_clatter_v3.wav',
    'pen_clatter_v4': 'games/audio/sfx/pen_clatter_v4.wav',
    'pen_fall': 'games/audio/sfx/pen_fall.wav',
    'pen_round_win': 'games/audio/sfx/pen_round_win.wav',
    'pen_start': 'games/audio/sfx/pen_start.wav',
    'pen_win': 'games/audio/sfx/pen_win.wav',
    'pen_lose': 'games/audio/sfx/pen_lose.wav',

    // Connect Four
    'connect4_drop_v1': 'games/audio/sfx/connect4_drop_v1.wav',
    'connect4_drop_v2': 'games/audio/sfx/connect4_drop_v2.wav',
    'connect4_drop_v3': 'games/audio/sfx/connect4_drop_v3.wav',
    'connect4_drop_v4': 'games/audio/sfx/connect4_drop_v4.wav',
    'connect4_settle_v1': 'games/audio/sfx/connect4_settle_v1.wav',
    'connect4_settle_v2': 'games/audio/sfx/connect4_settle_v2.wav',
    'connect4_start': 'games/audio/sfx/connect4_start.wav',
    'connect4_win': 'games/audio/sfx/connect4_win.wav',
    'connect4_lose': 'games/audio/sfx/connect4_lose.wav',

    // Party (WYR, Word Rush, Bluff)
    'party_pop_v1': 'games/audio/sfx/party_pop_v1.wav',
    'party_pop_v2': 'games/audio/sfx/party_pop_v2.wav',
    'party_pop_v3': 'games/audio/sfx/party_pop_v3.wav',
    'party_pop_v4': 'games/audio/sfx/party_pop_v4.wav',
    'party_swoosh': 'games/audio/sfx/party_swoosh.wav',
    'party_tick_slow': 'games/audio/sfx/party_tick_slow.wav',
    'party_tick_fast': 'games/audio/sfx/party_tick_fast.wav',
    'party_tick_urgent': 'games/audio/sfx/party_tick_urgent.wav',
    'party_correct': 'games/audio/sfx/party_correct.wav',
    'party_wrong': 'games/audio/sfx/party_wrong.wav',
    'party_start': 'games/audio/sfx/party_start.wav',
    'party_win': 'games/audio/sfx/party_win.wav',
    'party_lose': 'games/audio/sfx/party_lose.wav',

    // Roll Quest (Bounce)
    'bounce_boing_low': 'games/audio/sfx/bounce_boing_low.wav',
    'bounce_boing_med': 'games/audio/sfx/bounce_boing_med.wav',
    'bounce_boing_high': 'games/audio/sfx/bounce_boing_high.wav',
    'bounce_pickup_1': 'games/audio/sfx/bounce_pickup_1.wav',
    'bounce_pickup_2': 'games/audio/sfx/bounce_pickup_2.wav',
    'bounce_pickup_3': 'games/audio/sfx/bounce_pickup_3.wav',
    'bounce_pickup_4': 'games/audio/sfx/bounce_pickup_4.wav',
    'bounce_pickup_5': 'games/audio/sfx/bounce_pickup_5.wav',
    'bounce_hazard': 'games/audio/sfx/bounce_hazard.wav',
    'bounce_checkpoint': 'games/audio/sfx/bounce_checkpoint.wav',
    'bounce_start': 'games/audio/sfx/bounce_start.wav',
    'bounce_win': 'games/audio/sfx/bounce_win.wav',
    'bounce_lose': 'games/audio/sfx/bounce_lose.wav',

    // Cornhole
    'cornhole_whoosh_soft': 'games/audio/sfx/cornhole_whoosh_soft.wav',
    'cornhole_whoosh_med': 'games/audio/sfx/cornhole_whoosh_med.wav',
    'cornhole_whoosh_hard': 'games/audio/sfx/cornhole_whoosh_hard.wav',
    'cornhole_thud_v1': 'games/audio/sfx/cornhole_thud_v1.wav',
    'cornhole_thud_v2': 'games/audio/sfx/cornhole_thud_v2.wav',
    'cornhole_thud_v3': 'games/audio/sfx/cornhole_thud_v3.wav',
    'cornhole_thud_v4': 'games/audio/sfx/cornhole_thud_v4.wav',
    'cornhole_hole': 'games/audio/sfx/cornhole_hole.wav',
    'cornhole_bump_v1': 'games/audio/sfx/cornhole_bump_v1.wav',
    'cornhole_bump_v2': 'games/audio/sfx/cornhole_bump_v2.wav',
    'cornhole_slide': 'games/audio/sfx/cornhole_slide.wav',
    'cornhole_start': 'games/audio/sfx/cornhole_start.wav',
    'cornhole_win': 'games/audio/sfx/cornhole_win.wav',
    'cornhole_lose': 'games/audio/sfx/cornhole_lose.wav',

    // Bowling
    'bowling_roll_soft': 'games/audio/sfx/bowling_roll_soft.wav',
    'bowling_roll_med': 'games/audio/sfx/bowling_roll_med.wav',
    'bowling_roll_hard': 'games/audio/sfx/bowling_roll_hard.wav',
    'bowling_strike': 'games/audio/sfx/bowling_strike.wav',
    'bowling_pins_few_v1': 'games/audio/sfx/bowling_pins_few_v1.wav',
    'bowling_pins_few_v2': 'games/audio/sfx/bowling_pins_few_v2.wav',
    'bowling_gutter': 'games/audio/sfx/bowling_gutter.wav',
    'bowling_spare': 'games/audio/sfx/bowling_spare.wav',
    'bowling_start': 'games/audio/sfx/bowling_start.wav',
    'bowling_win': 'games/audio/sfx/bowling_win.wav',
    'bowling_lose': 'games/audio/sfx/bowling_lose.wav',

    // Crane Tower Rush (Stack)
    'stack_thunk_v1': 'games/audio/sfx/stack_thunk_v1.wav',
    'stack_thunk_v2': 'games/audio/sfx/stack_thunk_v2.wav',
    'stack_thunk_v3': 'games/audio/sfx/stack_thunk_v3.wav',
    'stack_thunk_v4': 'games/audio/sfx/stack_thunk_v4.wav',
    'stack_perfect_1': 'games/audio/sfx/stack_perfect_1.wav',
    'stack_perfect_2': 'games/audio/sfx/stack_perfect_2.wav',
    'stack_perfect_3': 'games/audio/sfx/stack_perfect_3.wav',
    'stack_perfect_4': 'games/audio/sfx/stack_perfect_4.wav',
    'stack_perfect_5': 'games/audio/sfx/stack_perfect_5.wav',
    'stack_perfect_6': 'games/audio/sfx/stack_perfect_6.wav',
    'stack_creak_v1': 'games/audio/sfx/stack_creak_v1.wav',
    'stack_creak_v2': 'games/audio/sfx/stack_creak_v2.wav',
    'stack_collapse': 'games/audio/sfx/stack_collapse.wav',
    'stack_start': 'games/audio/sfx/stack_start.wav',
    'stack_win': 'games/audio/sfx/stack_win.wav',
    'stack_lose': 'games/audio/sfx/stack_lose.wav',

    // Tap Tug-of-War
    'tug_creak_v1': 'games/audio/sfx/tug_creak_v1.wav',
    'tug_creak_v2': 'games/audio/sfx/tug_creak_v2.wav',
    'tug_creak_v3': 'games/audio/sfx/tug_creak_v3.wav',
    'tug_creak_v4': 'games/audio/sfx/tug_creak_v4.wav',
    'tug_effort_v1': 'games/audio/sfx/tug_effort_v1.wav',
    'tug_effort_v2': 'games/audio/sfx/tug_effort_v2.wav',
    'tug_effort_v3': 'games/audio/sfx/tug_effort_v3.wav',
    'tug_effort_v4': 'games/audio/sfx/tug_effort_v4.wav',
    'tug_cheer': 'games/audio/sfx/tug_cheer.wav',
    'tug_round_win': 'games/audio/sfx/tug_round_win.wav',
    'tug_start': 'games/audio/sfx/tug_start.wav',
    'tug_win': 'games/audio/sfx/tug_win.wav',
    'tug_lose': 'games/audio/sfx/tug_lose.wav',

    // Dots & Boxes
    'dots_pop_v1': 'games/audio/sfx/dots_pop_v1.wav',
    'dots_pop_v2': 'games/audio/sfx/dots_pop_v2.wav',
    'dots_pop_v3': 'games/audio/sfx/dots_pop_v3.wav',
    'dots_pop_v4': 'games/audio/sfx/dots_pop_v4.wav',
    'dots_box_p1': 'games/audio/sfx/dots_box_p1.wav',
    'dots_box_p2': 'games/audio/sfx/dots_box_p2.wav',
    'dots_start': 'games/audio/sfx/dots_start.wav',
    'dots_win': 'games/audio/sfx/dots_win.wav',
    'dots_lose': 'games/audio/sfx/dots_lose.wav',
  };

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
    if (!value) {
      await stopAll();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefKey, value);
    } catch (_) {
      // Ignore storage errors in restricted environments.
    }
  }

  /// Preload a list of sound IDs into the AudioCache so first play has zero lag.
  Future<void> preload(Iterable<String> soundIds) async {
    if (!await _ensureAudioAvailable()) return;
    try {
      final toLoad = soundIds
          .where((id) => !_preloaded.contains(id) && soundAssets.containsKey(id))
          .toList();
      if (toLoad.isEmpty) return;
      await AudioCache.instance.loadAll(
        toLoad.map((id) => soundAssets[id]!).toList(),
      );
      _preloaded.addAll(toLoad);
    } catch (_) {
      // Never crash in headless tests or unsupported environments.
    }
  }

  /// Preload all sounds whose ID starts with `[gamePrefix]_`.
  Future<void> preloadGame(String gamePrefix) {
    final prefix = '${gamePrefix}_';
    return preload(soundAssets.keys.where((k) => k.startsWith(prefix)));
  }

  Future<bool> _ensureAudioAvailable() async {
    if (_audioChecked) return _audioAvailable;
    _audioChecked = true;
    try {
      ServicesBinding.instance;
      await const MethodChannel('xyz.luan/audioplayers.global')
          .invokeMethod<void>('init');
      _audioAvailable = true;
    } catch (_) {
      _audioAvailable = false;
    }
    return _audioAvailable;
  }

  Future<AudioPlayer?> _nextPlayer() async {
    if (!await _ensureAudioAvailable()) return null;
    try {
      if (_pool.length < _poolSize) {
        final p = AudioPlayer();
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setPlayerMode(PlayerMode.lowLatency);
        _pool.add(p);
        return p;
      }
      final p = _pool[_poolIdx % _pool.length];
      _poolIdx = (_poolIdx + 1) % _pool.length;
      return p;
    } catch (_) {
      return null;
    }
  }

  /// Stop all currently playing sounds (call when leaving a game screen).
  Future<void> stopAll() async {
    for (final p in _pool) {
      try {
        await p.stop();
      } catch (_) {}
    }
  }

  /// Play a named sound ID with per-game balance and subtle organic variation.
  Future<void> play(
    String soundId, {
    double volume = 1.0,
    double pitchJitter = 0.04,
    double volumeJitter = 0.06,
  }) async {
    if (!_loaded) {
      await init();
    }
    if (!enabled.value) return;

    final assetPath = soundAssets[soundId];
    if (assetPath == null) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final last = _lastPlayedMs[soundId] ?? 0;
    if (nowMs - last < _debounceMs) return;
    _lastPlayedMs[soundId] = nowMs;

    final prefix = soundId.split('_').first;
    final balance = gameBalance[prefix] ?? 0.92;
    final volVar = 1.0 + ((_rng.nextDouble() * 2.0 - 1.0) * volumeJitter);
    final finalVol = (volume * balance * volVar).clamp(0.0, 1.0);
    final rate = 1.0 + ((_rng.nextDouble() * 2.0 - 1.0) * pitchJitter);

    try {
      final player = await _nextPlayer();
      if (player == null) return;
      await player.stop();
      await player.setVolume(finalVol);
      await player.setPlaybackRate(rate.clamp(0.88, 1.14));
      await player.play(AssetSource(assetPath));
    } catch (_) {
      // Never crash if audio hardware/plugin is unavailable (e.g. tests).
    }
  }

  /// Play a random variant `<baseId>_v1`..`<baseId>_v<count>`.
  void playVariant(String baseId, int count, {double volume = 1.0}) {
    final v = _rng.nextInt(count) + 1;
    play('${baseId}_v$v', volume: volume);
  }

  /// Play an intensity-mapped sound (`_soft`, `_med`, `_hard`), optionally with variants.
  void playIntensity(
    String baseId,
    double intensity01, {
    int variants = 0,
    double volume = 1.0,
  }) {
    final t = intensity01.clamp(0.0, 1.0);
    final lvl = t < 0.36 ? 'soft' : (t < 0.72 ? 'med' : 'hard');
    if (variants > 0) {
      final v = _rng.nextInt(variants) + 1;
      play('${baseId}_${lvl}_v$v', volume: volume);
    } else {
      play('${baseId}_$lvl', volume: volume);
    }
  }

  /// Play an escalating note `<baseId>_1`..`<baseId>_<maxStep>`.
  void playEscalating(String baseId, int step, int maxStep, {double volume = 1.0}) {
    final clamped = step.clamp(1, maxStep);
    play('${baseId}_$clamped', volume: volume, pitchJitter: 0.01);
  }

  // Legacy / generic UI convenience methods
  void playClick() => playVariant('app_click', 4, volume: 0.85);
  void playTap() => playVariant('app_click', 4, volume: 0.80);
  void playSwitch() => playVariant('app_tab', 2, volume: 0.85);
  void playDrop() => playVariant('stack_thunk', 4);
  void playPerfect() => playEscalating('stack_perfect', 1, 6);
  void playMiss() => play('party_wrong');
  void playThrow() => play('cornhole_whoosh_med');
  void playWin() => play('app_win');

  // Soft, non-fatiguing tabletop cues for Snakes & Ladders
  void playDiceShake() => playVariant('snl_dice', 4);
  void playTokenLand() => playVariant('snl_step', 4, volume: 0.8);
  void playLadderClimb() => playEscalating('snl_ladder', 3, 6);
  void playSnakeSlide() => play('snl_snake');
  void playSoftOvershoot() => playVariant('app_click', 4, volume: 0.7);
}
